@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/mqtt.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/emulator.dart';

Matcher fails(Problem problem) => throwsA(isA<StcException>().having((e) => e.problem, 'problem', problem));

/// App, firmware in its emulator, and a real stc-server, with encryption between them.
///
/// STC_SERVER=name:user:password, reachable on port 8883. STC_SERVER_CA is a directory
/// with the certificate of its authority as ca.crt, and as spiffs.bin, an image of the
/// emulator's file system that holds the same as certs.ar.
void main() {
  final List<String>? account = Platform.environment['STC_SERVER']?.split(':');
  final String? authority = Platform.environment['STC_SERVER_CA'];

  if (Emulator.binary == null || account == null || authority == null) {
    test('stc-server', () {}, skip: 'STC_EMULATOR, STC_SERVER or STC_SERVER_CA is not set');
    return;
  }

  final MQTT config = MQTT(server: account[0], port: 8883, user: account[1], pass: account[2]);

  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('an unknown authority is reported as such', () async {
    await expectLater(config.check(), fails(Problem.mqttCertificate));
  });

  group('trusted', () {
    setUpAll(() => SecurityContext.defaultContext.setTrustedCertificates('$authority/ca.crt'));

    test('login is checked', () async {
      await config.check();
      await expectLater(
        MQTT(server: config.server, port: 8883, user: config.user, pass: 'wrong').check(),
        fails(Problem.mqttLogin),
      );
      await expectLater(
        MQTT(server: '127.0.0.1', port: 8883, user: config.user, pass: config.pass).check(),
        fails(Problem.mqttCertificate), // it was issued for a name
      );
    });

    test('the box obeys the phone far away', () async {
      SharedPreferences.setMockInitialValues({'/version': 2});
      FlutterSecureStorage.setMockInitialValues({});
      final Emulator device = await Emulator.create(files: File('$authority/spiffs.bin'));
      addTearDown(device.dispose);
      addTearDown(MQTT.disconnect);
      Device.fixedAddress = device.address;

      await device.press();
      await Device.pair();
      await Api.configWifi('HomeNet', 'secret pass&1=%');

      while (await Api.wifiStatus() != 'connected') {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      await Api.configMQTT(config);
      await MQTT.save(config);
      await Api.debugQuery(); // tells the app the address in the topics

      final Stopwatch clock = Stopwatch()..start();
      String? arrived;

      // the server keeps nothing, so a message is lost until the box has logged in
      while (arrived != '296.65') {
        expect(clock.elapsed, lessThan(const Duration(seconds: 40)), reason: device.get('log'));
        await MQTT.publish(Api.controlForm(enabled: true, controlValue: 23.5));
        await Future<void>.delayed(const Duration(milliseconds: 500));
        arrived = (await Api.debugQuery())['controlValue'];
      }

      expect(device.get('log'), contains('MQTT_CONNECTED'));
    });
  });
}
