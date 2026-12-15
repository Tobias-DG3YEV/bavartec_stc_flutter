import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Secrets (device pairing key, Wi-Fi and MQTT passwords) live in the platform
/// keystore (Android Keystore / iOS Keychain), never in SharedPreferences.
class SecureStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static const String pairingKey = '/auth/key';

  static Future<String> read(final String key) async {
    try {
      return await _storage.read(key: key);
    } catch (e) {
      // keystore unavailable or corrupted: behave as "not set" instead of crashing
      return null;
    }
  }

  static Future<void> write(final String key, final String value) async {
    if (value == null) {
      await _storage.delete(key: key);
    } else {
      await _storage.write(key: key, value: value);
    }
  }

  /// Reads a secret that older app versions kept in SharedPreferences. If only
  /// the legacy copy exists it is moved into secure storage and erased.
  static Future<String> readMigrating(final String key) async {
    final String secure = await read(key);

    if (secure != null) {
      return secure;
    }

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String legacy = prefs.getString(key);

    if (legacy != null) {
      await write(key, legacy);
      await prefs.remove(key);
    }

    return legacy;
  }
}

/// STC-Auth v1 client. Protocol: docs/PROTOCOL.md in the firmware repository;
/// reference implementation and test vectors: tools/stc_client.py there.
///
///   kmac = HMAC(K, "stc-mac-v1")      kenc = HMAC(K, "stc-enc-v1")
///   Authorization: STC n=<nonce>,m=HMAC(kmac, n \n METHOD \n URI \n BODY)
///   secret field = "e" + hex(64 bytes: [len][data][0...] XOR keystream)
class StcAuth {
  StcAuth._(this._kmac, this._kenc);

  static const int fieldLength = 64;

  final List<int> _kmac;
  final List<int> _kenc;

  /// The pairing key as stored: 64 hex digits.
  static StcAuth fromHex(final String keyHex) {
    final List<int> key = _fromHex(keyHex);

    if (key == null || key.length != 32) {
      return null;
    }

    return StcAuth._(_hmac(key, utf8.encode('stc-mac-v1')), _hmac(key, utf8.encode('stc-enc-v1')));
  }

  static Future<StcAuth> load() async {
    final String keyHex = await SecureStore.read(SecureStore.pairingKey);
    return keyHex == null ? null : fromHex(keyHex);
  }

  static bool isValidKeyHex(final String keyHex) => fromHex(keyHex) != null;

  String authorization(final String nonce, final String method, final String uri, final String body) {
    final List<int> message = <int>[]
      ..addAll(utf8.encode('$nonce\n$method\n$uri\n'))
      ..addAll(utf8.encode(body));
    return 'STC n=$nonce,m=${_toHex(_hmac(_kmac, message))}';
  }

  /// Encrypts one secret form field. Throws ArgumentError if it is longer than 63 bytes.
  String encryptField(final String nonce, final String label, final String secret) {
    final List<int> data = utf8.encode(secret);

    if (data.length > fieldLength - 1) {
      throw ArgumentError('secret too long');
    }

    final List<int> plain = List<int>.filled(fieldLength, 0);
    plain[0] = data.length;
    plain.setRange(1, 1 + data.length, data);

    final List<int> stream = _keystream(nonce, label, fieldLength);
    final List<int> cipher = List<int>.generate(fieldLength, (final int i) => plain[i] ^ stream[i]);
    return 'e${_toHex(cipher)}';
  }

  List<int> _keystream(final String nonce, final String label, final int length) {
    final List<int> out = <int>[];

    for (int i = 0; out.length < length; i++) {
      final List<int> message = <int>[]
        ..addAll(utf8.encode(nonce + label))
        ..addAll(<int>[(i >> 24) & 0xff, (i >> 16) & 0xff, (i >> 8) & 0xff, i & 0xff]);
      out.addAll(_hmac(_kenc, message));
    }

    return out.sublist(0, length);
  }

  static List<int> _hmac(final List<int> key, final List<int> message) {
    return Hmac(sha256, key).convert(message).bytes;
  }

  static String _toHex(final List<int> bytes) {
    return bytes.map((final int b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static List<int> _fromHex(final String hex) {
    if (hex == null || hex.length.isOdd) {
      return null;
    }

    final List<int> out = <int>[];

    for (int i = 0; i < hex.length; i += 2) {
      final int value = int.tryParse(hex.substring(i, i + 2), radix: 16);

      if (value == null) {
        return null;
      }

      out.add(value);
    }

    return out;
  }
}
