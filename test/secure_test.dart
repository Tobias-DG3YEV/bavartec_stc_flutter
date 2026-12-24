import 'dart:convert';
import 'dart:io';

import 'package:bavartec_stc/http.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // made by tools/make_vectors.py with the firmware's reference client
  final Map<String, dynamic> v =
      jsonDecode(File('test/support/stc2_vectors.json').readAsStringSync()) as Map<String, dynamic>;
  List<int> hex(String name) => fromHex(v[name] as String)!;

  Map<String, String> pairReply() => {
    'k': '${v['slot']}',
    'pub': v['pubDev'] as String,
    'confirm': v['confirm'] as String,
  };

  group('pairing', () {
    test('agrees on the key of the reference client', () async {
      final PairingRequest request = await PairingRequest.create(hex('seedApp'));
      expect(toHex(request.publicKey), v['pubApp']);

      final Pairing pairing = (await request.finish(pairReply()))!;
      expect(pairing.slot, v['slot']);
      expect(toHex(pairing.key), v['key']);
    });

    test('refuses a wrong confirmation, a zero key and malformed replies', () async {
      final PairingRequest request = await PairingRequest.create(hex('seedApp'));
      final String confirm = v['confirm'] as String;
      final String flipped = (confirm[0] == '0' ? '1' : '0') + confirm.substring(1);

      expect(await request.finish({...pairReply(), 'confirm': flipped}), isNull);
      expect(await request.finish({...pairReply(), 'pub': '00' * 32}), isNull);
      expect(await request.finish({...pairReply(), 'pub': '00'}), isNull);
      expect(await request.finish({...pairReply(), 'k': 'x'}), isNull);
      expect(await request.finish(const {}), isNull);
    });

    test('makes a new key each time', () async {
      expect((await PairingRequest.create()).publicKey, isNot((await PairingRequest.create()).publicKey));
    });

    test('is stored and read back', () async {
      FlutterSecureStorage.setMockInitialValues({});
      expect(await Pairing.load(), isNull);
      await Pairing.save(Pairing(3, hex('key')));
      final Pairing pairing = (await Pairing.load())!;
      expect((pairing.slot, toHex(pairing.key)), (3, v['key']));
      await Pairing.save(null);
      expect(await Pairing.load(), isNull);
    });
  });

  group('call', () {
    late Pairing pairing;

    setUp(() => pairing = Pairing(v['slot'] as int, hex('key')));

    Future<SealedCall> seal() {
      return SealedCall.seal(pairing, hex('nonce'), v['path'] as String, v['form'] as String, client: hex('client'));
    }

    test('encrypts like the reference client', () async {
      final SealedCall call = await seal();
      expect(call.authorization, v['authorization']);
      expect(call.body, v['body']);
    });

    test('reads the reply', () async {
      expect(await (await seal()).open(v['reply'] as String), (v['status'], v['text']));
    });

    test('refuses a changed reply', () async {
      final SealedCall call = await seal();
      final String reply = v['reply'] as String;

      expect(await call.open(reply.replaceFirst('200:', '204:')), isNull);
      expect(await call.open(reply.substring(0, reply.length - 2)), isNull);
      expect(await call.open('${reply.substring(0, reply.length - 1)}${reply.endsWith('0') ? '1' : '0'}'), isNull);
      expect(await call.open('200:'), isNull);
      expect(await call.open('unauthorized'), isNull);
    });

    test('never repeats a key', () async {
      final SealedCall a = await SealedCall.seal(pairing, hex('nonce'), '/log', '');
      final SealedCall b = await SealedCall.seal(pairing, hex('nonce'), '/log', '');
      expect(a.body, isNot(b.body));
    });
  });

  test('form encoding survives every character', () {
    final Map<String, String> fields = (v['fields'] as Map<String, dynamic>).cast<String, String>();
    expect(Uri.splitQueryString(Http.urlEncode(fields)), fields);
    expect(Http.urlEncode({'a': null, 'b': ''}), 'b=');
  });

  test('hex', () {
    expect(fromHex('00fF10'), [0, 255, 16]);
    expect(fromHex('0'), isNull);
    expect(fromHex('+1'), isNull);
    expect(fromHex('0011', 1), isNull);
    expect(fromHex(null), isNull);
  });

  group('first start', () {
    test('after a reinstallation: forgets what the iOS keychain kept', () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({SecureStore.pairingKey: '0:${v['key']}'});
      await SecureStore.prepare();
      expect(await Pairing.load(), isNull);
    });

    test('of version 2 over version 1: moves the MQTT password, erases the rest', () async {
      SharedPreferences.setMockInitialValues({
        '/config/mqtt/server': 'mqtt.example.org',
        '/config/mqtt/pass': 'old secret',
        '/config/wifi/ssid': 'HomeNet',
        '/config/wifi/pass': 'wifi secret',
        '/debug/query/mqtt.user': 'somebody',
        '/control/valueH': 21.5,
      });
      FlutterSecureStorage.setMockInitialValues({'/auth/key': 'ab' * 32});
      await SecureStore.prepare();

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'/config/mqtt/server', '/control/valueH', '/version'});
      expect(await SecureStore.read('/config/mqtt/pass'), 'old secret');
      expect(await SecureStore.read('/auth/key'), isNull);
    });

    test('later starts change nothing', () async {
      SharedPreferences.setMockInitialValues({'/version': 2});
      FlutterSecureStorage.setMockInitialValues({SecureStore.pairingKey: '0:${v['key']}'});
      await SecureStore.prepare();
      expect(await Pairing.load(), isNotNull);
    });
  });
}
