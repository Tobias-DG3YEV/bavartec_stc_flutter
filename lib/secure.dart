import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Secrets (pairing key, MQTT password) live in the platform keystore (Android
/// Keystore, iOS Keychain), never in SharedPreferences. They stay on this phone:
/// not in backups, not in the iCloud keychain.
class SecureStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device),
  );

  static const String pairingKey = '/auth/stc2';

  static Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (e) {
      // keystore unavailable or corrupted: behave as "not set" instead of crashing
      return null;
    }
  }

  static Future<void> write(String key, String? value) async {
    if (value == null) {
      await _storage.delete(key: key);
    } else {
      await _storage.write(key: key, value: value);
    }
  }

  /// Runs once per start, before anything reads a secret.
  static Future<void> prepare() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    if (prefs.getInt('/version') == 2) {
      return;
    }

    if (prefs.getKeys().isEmpty) {
      // iOS keeps the keychain when an app is deleted. A fresh installation must
      // not find the keys of an earlier one, perhaps of the phone's last owner.
      await _storage.deleteAll();
    } else {
      // Version 1 kept passwords in the preferences, and more than it needed.
      final String? pass = prefs.getString('/config/mqtt/pass');

      if (pass != null) {
        await write('/config/mqtt/pass', pass);
      }

      await write('/auth/key', null);
      await write('/config/wifi/pass', null);

      for (final String key in prefs.getKeys()) {
        if (key == '/config/mqtt/pass' || key.startsWith('/config/wifi/') || key.startsWith('/debug/query/')) {
          await prefs.remove(key);
        }
      }
    }

    await prefs.setInt('/version', 2);
  }
}

String toHex(List<int> bytes) => bytes.map((int b) => b.toRadixString(16).padLeft(2, '0')).join();

/// Null unless [text] is exactly [length] bytes in hex.
List<int>? fromHex(String? text, [int? length]) {
  if (text == null || text.length.isOdd || !RegExp(r'^[0-9a-fA-F]*$').hasMatch(text)) {
    return null;
  }

  if (length != null && text.length != 2 * length) {
    return null;
  }

  return [for (int i = 0; i < text.length; i += 2) int.parse(text.substring(i, i + 2), radix: 16)];
}

List<int> randomBytes(int length) {
  final Random random = Random.secure();
  return List<int>.generate(length, (int i) => random.nextInt(256));
}

bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) {
    return false;
  }

  int difference = 0;

  for (int i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }

  return difference == 0;
}

/// Salt "none" of RFC 5869 is a block of zeros.
Future<List<int>> hkdf(List<int> key, List<int>? salt, List<int> info, int length) async {
  final SecretKey out = await Hkdf(
    hmac: Hmac.sha256(),
    outputLength: length,
  ).deriveKey(secretKey: SecretKey(key), nonce: salt ?? List<int>.filled(32, 0), info: info);
  return out.extractBytes();
}

// STC2 client. Protocol: docs/PROTOCOL.md in the firmware repository, reference
// client: tools/stc_client.py there. test/secure_test.dart checks this code
// against vectors made with the reference client.

/// The result of a pairing: this phone's slot in the controller and the shared key.
class Pairing {
  const Pairing(this.slot, this.key);

  final int slot;
  final List<int> key;

  static Pairing? parse(String? text) {
    final List<String> parts = (text ?? '').split(':');
    final int? slot = int.tryParse(parts.first);
    final List<int>? key = parts.length == 2 ? fromHex(parts[1], 32) : null;
    return slot == null || key == null ? null : Pairing(slot, key);
  }

  static Future<Pairing?> load() async => parse(await SecureStore.read(SecureStore.pairingKey));

  static Future<void> save(Pairing? pairing) {
    return SecureStore.write(SecureStore.pairingKey, pairing == null ? null : '${pairing.slot}:${toHex(pairing.key)}');
  }
}

/// The app's half of the key agreement.
class PairingRequest {
  PairingRequest._(this._keyPair, this.publicKey);

  static final X25519 _x25519 = X25519();

  final SimpleKeyPair _keyPair;
  final List<int> publicKey;

  /// [seed]: private key, for tests only.
  static Future<PairingRequest> create([List<int>? seed]) async {
    final SimpleKeyPair keyPair = seed == null ? await _x25519.newKeyPair() : await _x25519.newKeyPairFromSeed(seed);
    return PairingRequest._(keyPair, (await keyPair.extractPublicKey()).bytes);
  }

  /// Null if the reply is malformed or its confirmation is wrong.
  Future<Pairing?> finish(Map<String, String> reply) async {
    final int? slot = int.tryParse(reply['k'] ?? '');
    final List<int>? devicePublic = fromHex(reply['pub'], 32);
    final List<int>? confirm = fromHex(reply['confirm'], 32);

    if (slot == null || devicePublic == null || confirm == null) {
      return null;
    }

    final SecretKey secret = await _x25519.sharedSecretKey(
      keyPair: _keyPair,
      remotePublicKey: SimplePublicKey(devicePublic, type: KeyPairType.x25519),
    );
    final List<int> shared = await secret.extractBytes();

    if (shared.every((int b) => b == 0)) {
      return null;
    }

    final List<int> key = await hkdf(shared, null, [...utf8.encode('stc2-pair'), ...publicKey, ...devicePublic], 32);
    final Mac expected = await Hmac.sha256().calculateMac(utf8.encode('stc2-confirm'), secretKey: SecretKey(key));
    return constantTimeEquals(expected.bytes, confirm) ? Pairing(slot, key) : null;
  }
}

/// One encrypted call: the request to send, and the way to read its reply.
class SealedCall {
  SealedCall._(this._pairing, this._salt, this.authorization, this.body);

  static final Chacha20 _aead = Chacha20.poly1305Aead();
  static const int _macLength = 16;

  final Pairing _pairing;
  final List<int> _salt;

  final String authorization;
  final String body;

  /// [nonce]: from the controller. [client]: this side's random part, given only by tests.
  static Future<SealedCall> seal(
    Pairing pairing,
    List<int> nonce,
    String path,
    String form, {
    List<int>? client,
  }) async {
    client ??= randomBytes(16);

    final List<int> salt = [...nonce, ...client];
    final List<int> okm = await hkdf(pairing.key, salt, utf8.encode('stc2-req'), 44);
    final SecretBox box = await _aead.encrypt(
      utf8.encode(form),
      secretKey: SecretKey(okm.sublist(0, 32)),
      nonce: okm.sublist(32),
      aad: utf8.encode('POST $path'),
    );

    return SealedCall._(
      pairing,
      salt,
      'STC2 k=${pairing.slot},n=${toHex(nonce)},c=${toHex(client)}',
      toHex([...box.cipherText, ...box.mac.bytes]),
    );
  }

  /// Status and text of the reply; null if the paired controller did not write it.
  Future<(int, String)?> open(String reply) async {
    final int colon = reply.indexOf(':');
    final int? status = colon < 0 ? null : int.tryParse(reply.substring(0, colon));
    final List<int>? sealed = colon < 0 ? null : fromHex(reply.substring(colon + 1).trim());

    if (status == null || sealed == null || sealed.length < _macLength) {
      return null;
    }

    final List<int> okm = await hkdf(_pairing.key, _salt, utf8.encode('stc2-res'), 44);
    final int length = sealed.length - _macLength;

    try {
      final List<int> clear = await _aead.decrypt(
        SecretBox(sealed.sublist(0, length), nonce: okm.sublist(32), mac: Mac(sealed.sublist(length))),
        secretKey: SecretKey(okm.sublist(0, 32)),
        aad: utf8.encode(reply.substring(0, colon)),
      );
      return (status, utf8.decode(clear, allowMalformed: true));
    } on SecretBoxAuthenticationError {
      return null;
    }
  }
}
