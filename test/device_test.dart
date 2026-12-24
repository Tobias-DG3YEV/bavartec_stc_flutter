@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/http.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:bavartec_stc/mqtt.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:bavartec_stc/tz.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/broker.dart';
import 'support/emulator.dart';

Matcher fails(Problem problem) => throwsA(isA<StcException>().having((e) => e.problem, 'problem', problem));

/// The app's client against the real firmware in its emulator.
void main() {
  if (Emulator.binary == null) {
    test('emulator', () {}, skip: 'STC_EMULATOR is not set');
    return;
  }

  late Emulator device;

  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  Device.hostname = 'no-such-device';

  setUp(() async {
    SharedPreferences.setMockInitialValues({'/version': 2});
    FlutterSecureStorage.setMockInitialValues({});
    device = await Emulator.create();
    Device.fixedAddress = device.address;
  });

  tearDown(() async {
    MQTT.disconnect();
    await device.dispose();
  });

  Future<void> pair() async {
    await device.press();
    await Device.pair();
  }

  test('pairs only while the window is open', () async {
    await expectLater(Device.pair(), fails(Problem.pairingClosed));
    await expectLater(Api.debugQuery(), fails(Problem.unpaired));
    expect((await Device.status()).open, isFalse);

    await device.press();
    expect((await Device.status()).open, isTrue);
    await Device.pair();

    final DeviceStatus status = await Device.status();
    expect((status.open, status.paired), (false, true));
    expect((await Api.debugQuery())['pairs'], '1');
  });

  test('settings arrive, wrong ones are refused', () async {
    await pair();
    await Api.control(Api.controlForm(enabled: true, controlValue: 21.5, nightValue: 17, weekly: ['01' * 84]));

    final Map<String, String> settings = await Api.debugQuery();
    expect(settings['controlValue'], '294.65');
    expect(settings['nightValue'], '290.15');
    expect(settings['tz'], posixTimeZone());

    await expectLater(Api.control({'controlValue': '500'}), fails(Problem.refused));
    await expectLater(Api.configSensor('NOSUCH'), fails(Problem.refused));
    await expectLater(Api.update(), fails(Problem.unsupported));
    expect(await Api.configSensor('PT1000'), 'P10');
  });

  test('many calls at once wait for each other', () async {
    await pair();
    final List<Map<String, String>> replies = await Future.wait([for (int i = 0; i < 40; i++) Api.debugListen()]);
    expect(replies.every((Map<String, String> r) => r.containsKey('sensorVoltage')), isTrue);
  });

  test('a removed phone notices', () async {
    await pair();
    final Pairing first = (await Pairing.load())!;
    await pair();
    await Pairing.save(first);
    await Api.forget();
    await Pairing.save(first);
    await expectLater(Api.debugQuery(), fails(Problem.unpaired));
  });

  test('a stranger at the address of the device cannot answer', () async {
    await pair();
    final Pairing real = (await Pairing.load())!;
    await Pairing.save(Pairing(real.slot, [...real.key]..[0] ^= 1));

    for (int i = 0; i < 2; i++) {
      await expectLater(Api.debugQuery(), fails(Problem.unpaired));
    }

    // each call tries twice; the fifth failure blocks this address
    await expectLater(Api.debugQuery(), fails(Problem.locked));
  });

  test('event log, and what counts as news', () async {
    await pair();
    final List<LogEntry> log = await Api.log();
    expect(log.map((LogEntry e) => e.event), [3, 2]); // paired, setup opened
    expect(log.first.number, greaterThan(log.last.number));
    await Monitor.markSeen(log);
    expect(await Monitor.seenEvents(), log.first.number);
  });

  test('factory reset and restart', () async {
    await pair();
    await Api.restart();
    await device.restarted();
    await Api.debugQuery();
    await Api.factoryReset();
    await device.restarted();
    expect((await Device.status()).paired, isFalse);
    expect(await Pairing.load(), isNull);
  });

  test('remote control through a broker', () async {
    final Broker broker = await Broker.start('me', 'p&=% ü');
    addTearDown(broker.stop);

    await pair();
    await Api.configWifi('HomeNet', 'secret pass&1=%');

    while (await Api.wifiStatus() != 'connected') {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    final Map<String, String> form = Api.controlForm(enabled: true, controlValue: 23.5, nightValue: 16);
    await expectLater(MQTT.publish(form), fails(Problem.mqttMissing));

    final MQTT config = MQTT(server: '127.0.0.1', port: broker.port, user: 'me', pass: 'p&=% ü');
    await Api.configMQTT(config);
    await MQTT.save(config);

    final String mac = (await Api.debugQuery())['macSTA']!;
    final Stopwatch clock = Stopwatch()..start();

    while (!broker.subscribed('user/me/device/$mac/controlValue')) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 30)), reason: 'the device must subscribe');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    await MQTT.publish(form);
    expect(
      broker.messages,
      containsAll(['user/me/device/$mac/controlValue=296.65', 'user/me/device/$mac/enabled=true']),
    );

    Map<String, String> settings = const {};

    while (settings['controlValue'] != '296.65' || settings['nightValue'] != '289.15') {
      expect(clock.elapsed, lessThan(const Duration(seconds: 40)), reason: 'the device must take it over: $settings');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      settings = await Api.debugQuery();
    }

    // a wrong password is a failure, not a success without effect
    await MQTT.save(MQTT(server: '127.0.0.1', port: broker.port, user: 'me', pass: 'wrong'));
    await expectLater(MQTT.publish(form), fails(Problem.mqttFailed));
  });

  test('an address that belongs to something else by now', () async {
    final HttpServer printer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(printer.close);
    printer.listen((HttpRequest request) => (request.response..write('<html>')).close());

    Device.fixedAddress = null;
    Device.forgetAddress();
    SharedPreferences.setMockInitialValues({'/version': 2, '/device/address': '127.0.0.1:${printer.port}'});
    await expectLater(Device.status(), fails(Problem.notFound));

    SharedPreferences.setMockInitialValues({'/version': 2, '/device/address': device.address});
    expect((await Device.status()).open, isFalse);
  });

  test('nobody there', () async {
    await device.stop();
    await expectLater(Device.status(), fails(Problem.notFound));
    expect(await Http.send('GET', 'http://${device.address}/'), isNull);
  });
}
