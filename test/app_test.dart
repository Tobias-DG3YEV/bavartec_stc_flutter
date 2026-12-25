@Timeout(Duration(minutes: 3))
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/components/control/bigslider.dart';
import 'package:bavartec_stc/components/control/weekslider.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/i18n.dart';
import 'package:bavartec_stc/main.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:bavartec_stc/mqtt.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/broker.dart';
import 'support/emulator.dart';

/// The whole app, operated like a user would, with the real firmware in its emulator.
///
/// If STC_SCREENSHOTS names a directory, it also saves a picture of every page.
void main() {
  final LiveTestWidgetsFlutterBinding binding = LiveTestWidgetsFlutterBinding();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  HttpOverrides.global = null;

  if (Emulator.binary == null) {
    test('emulator', () {}, skip: 'STC_EMULATOR is not set');
    return;
  }

  const MethodChannel channel = MethodChannel('bavartec');
  final MyLocalizations text = MyLocalizations(const Locale('en'));
  final List<String> native = [];
  final GlobalKey picture = GlobalKey();
  late Emulator device;

  /// What the phone's system does when the app wants to join the device's network.
  String? joinError;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'/version': 2});
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'STC',
      packageName: 'de.bavartec.stc',
      version: '2.0.0',
      buildNumber: '20',
      buildSignature: '',
    );
    native.clear();
    joinError = null;
    device = await Emulator.create();
    Device.setupAddress = device.address;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      native.add(call.method);

      if (call.method == 'joinSetup' && joinError != null) {
        throw PlatformException(code: joinError!);
      }

      return null;
    });
  });

  tearDown(() async {
    MQTT.disconnect();
    Device.fixedAddress = null;
    Device.forgetAddress();
    await device.dispose();
  });

  Future<void> open(WidgetTester tester, String route, {Locale locale = const Locale('en')}) async {
    await binding.setSurfaceSize(const Size(390, 844)); // iPhone 14
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(() => binding.setSurfaceSize(null));
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(const SizedBox()); // the navigator would keep its page otherwise
    await tester.pumpWidget(
      RepaintBoundary(
        key: picture,
        child: MyApp(key: UniqueKey(), initialRoute: route),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> until(WidgetTester tester, bool Function() condition, String what, {int seconds = 25}) async {
    final Stopwatch clock = Stopwatch()..start();

    while (!condition()) {
      if (clock.elapsed > Duration(seconds: seconds)) {
        final Iterable<String?> shown = tester.widgetList<Text>(find.byType(Text)).map((Text t) => t.data);
        fail('waited in vain for $what; on the screen: ${shown.join(' | ')}');
      }

      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> see(WidgetTester tester, String wanted) {
    return until(tester, () => find.textContaining(wanted).evaluate().isNotEmpty, '"$wanted"');
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await until(tester, () => finder.evaluate().isNotEmpty, '$finder');
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder button(String label) => find.widgetWithText(OutlinedButton, label);

  Future<void> shoot(WidgetTester tester, String name) async {
    final String? directory = Platform.environment['STC_SCREENSHOTS'];

    if (directory != null) {
      await tester.pump(const Duration(milliseconds: 400));
      final RenderRepaintBoundary boundary = picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final ui.Image image = await boundary.toImage(pixelRatio: 2);
      final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$directory/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    }
  }

  /// Reads a setting of the device without disturbing the page.
  Future<String?> setting(String name) async => (await Api.debugQuery())[name];

  setUpAll(() async {
    // otherwise every letter is a box
    final String? fonts = Platform.environment['STC_FONTS'];

    if (fonts != null) {
      for (final (String family, String file) in [
        ('Roboto', 'Roboto-Regular.ttf'),
        ('Roboto', 'Roboto-Bold.ttf'),
        ('Roboto', 'Roboto-Medium.ttf'),
        ('MaterialIcons', 'MaterialIcons-Regular.otf'),
      ]) {
        final ByteData data = ByteData.sublistView(File('$fonts/$file').readAsBytesSync());
        await (FontLoader(family)..addFont(Future<ByteData>.value(data))).load();
      }
    }
  });

  testWidgets('from the first start to remote control', (WidgetTester tester) async {
    final Broker broker = await Broker.start('me', 'broker pass');
    addTearDown(broker.stop);

    // --- Wi-Fi
    await open(tester, '/config/wifi');
    await shoot(tester, '01-wifi-intro');
    await tap(tester, button(text.configWifiJoin));
    expect(native, ['joinSetup']);
    await see(tester, text.problem(Problem.pairingClosed)); // the button was not held yet
    await shoot(tester, '02-wifi-waiting');
    await device.press();

    await see(tester, 'HomeNet');
    expect(await Pairing.load(), isNotNull);
    expect(find.text(text.problem(Problem.pairingClosed)), findsNothing);
    await shoot(tester, '03-wifi-networks');

    await tester.enterText(find.byType(TextField), 'wrong password');
    await tap(tester, button(text.submit));
    await see(tester, text.configWifiRefused);

    await until(tester, () => find.byType(TextField).evaluate().isNotEmpty, 'the password field');
    await tester.enterText(find.byType(TextField), 'secret pass&1=%');
    await tap(tester, button(text.submit));
    // from here on the device is in the home network
    (await SharedPreferences.getInstance()).setString('/device/address', device.address).ignore();
    await see(tester, text.configWifiOk);
    await shoot(tester, '04-wifi-done');
    expect(native.last, 'leaveSetup');
    expect(Monitor.instance.held, isFalse);

    // --- sensor: a PT1000 at 10 °C, 1039 ohms; the switches start in the right position
    device.sensor(1039, 3300);
    await tap(tester, button(text.doContinue));
    await see(tester, text.configSensorStart.substring(0, 40));
    await shoot(tester, '05-sensor-start');
    await tap(tester, button(text.doContinue));
    await see(tester, text.configSensorDIP);
    expect(await setting('enabled'), 'false');
    await shoot(tester, '06-sensor-switches');
    await tap(tester, button(text.done));
    await see(tester, text.configSensorChoose.substring(0, 20));
    await tester.enterText(find.byType(TextField), '10,5');
    await until(tester, () => find.textContaining('PT1000').evaluate().isNotEmpty, 'the sensor');
    await shoot(tester, '07-sensor-choice');
    expect(tester.widget<OutlinedButton>(button(text.doContinue)).enabled, isFalse); // three come close
    await tap(tester, find.textContaining('PT1000 '));
    await tap(tester, button(text.doContinue));
    await see(tester, text.configSensorVerified);
    await shoot(tester, '08-sensor-verified');
    expect(await setting('sensor'), 'PT1000');
    await tap(tester, button(text.finish));
    await until(tester, () => find.byType(OutlinedButton).evaluate().length == 3, 'the first page');
    expect(await setting('enabled'), 'true');
    await shoot(tester, '09-home');

    // --- schedule
    await tap(tester, button(text.routes['/control']!));
    await until(tester, () => find.byType(BigSlider).evaluate().length == 2, 'the control page');
    await tester.pump(const Duration(seconds: 1));

    final Finder day = find.byType(BigSlider).last;
    final Rect dial = tester.getRect(day);
    await tester.tapAt(dial.center + Offset(dial.width * 0.3, 0)); // at 3 o'clock: 5/6 of 12..28 degrees
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<BigSlider>(day).newValue, 25.5);
    await tester.dragFrom(dial.center + Offset(dial.width * 0.3, 0), Offset(-dial.width * 0.3, -dial.width * 0.3));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<BigSlider>(day).newValue, 20); // at 12 o'clock: the middle
    await tester.tapAt(dial.center + Offset(dial.width * 0.3, 0));
    await tester.pump(const Duration(milliseconds: 200));

    // Monday from 0:00 to 3:00
    final Rect week = tester.getRect(find.byType(WeekSlider));
    double hour(double h) => week.left + WeekSliderPainter.margin + WeekSliderPainter.innerWidth(week.width) * h / 24;
    final double high = week.top + week.height / 14;
    final TestGesture finger = await tester.startGesture(Offset(hour(0.5), high));

    for (double h = 0.5; h < 3; h += 0.25) {
      await finger.moveTo(Offset(hour(h), high));
    }

    await finger.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(printWeekly(tester.widget<WeekSlider>(find.byType(WeekSlider)).times).first, '111000111000000001111100');
    await shoot(tester, '10-control');
    await tap(tester, button(text.save));
    await see(tester, text.submitOkLocal);
    expect(await setting('controlValue'), '298.65');

    // --- remote control
    await open(tester, '/config/mqtt');
    await shoot(tester, '11-mqtt');
    await tap(tester, find.text(MQTT.defaultServer));
    await tap(tester, find.text(text.custom).last);
    await tester.enterText(find.widgetWithText(TextField, text.server), '127.0.0.1');
    await tester.enterText(find.widgetWithText(TextField, text.port), '${broker.port}');
    await tester.enterText(find.widgetWithText(TextField, text.username), 'me');
    await tester.enterText(find.widgetWithText(TextField, text.password), 'broker pass');
    await shoot(tester, '12-mqtt-custom');
    await tap(tester, button(text.submit));
    await see(tester, text.configMQTTOk);
    final String mac = (await setting('macSTA'))!;
    await until(tester, () => broker.subscribed('user/me/device/$mac/enabled'), 'the device at the broker');

    // away from home: the device answers no call from here, but the broker reaches it
    await open(tester, '/control');
    await tester.pump(const Duration(seconds: 1));
    expect(await MQTT.connect(), isTrue);
    Monitor.instance.device = Light.red;
    final Rect night = tester.getRect(find.byType(BigSlider).first);
    await tester.tapAt(night.center - Offset(night.width * 0.3, 0)); // at 9 o'clock: 1/6
    await tester.pump(const Duration(milliseconds: 200));
    await tap(tester, button(text.save));
    await see(tester, text.submitOkRemote);
    expect(broker.messages, contains('user/me/device/$mac/nightValue=287.65'));
    await tester.pump(const Duration(seconds: 1));
    expect(await setting('nightValue'), '287.65');
  });

  testWidgets('joining by hand, and a second phone', (WidgetTester tester) async {
    joinError = 'denied';
    await device.stop(); // out of reach until the phone is in its network
    await open(tester, '/config/wifi');
    await tap(tester, button(text.configWifiJoin));
    await see(tester, text.configWifiDenied);
    expect(native, ['joinSetup', 'useWifi']);
    await device.start();
    await device.press();
    await see(tester, 'HomeNet'); // found all the same

    // leaving the page halfway gives the phone its network back
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    expect(native.last, 'leaveSetup');
    expect(Device.fixedAddress, isNull);

    // another phone pairs over the pairing page
    Device.fixedAddress = device.address;
    await Pairing.save(null);
    await open(tester, '/config/pair');
    await see(tester, text.configPairClosed);
    expect(tester.widget<OutlinedButton>(button(text.configPairButton)).enabled, isFalse);
    await device.press();
    await see(tester, text.configPairOpen.substring(0, 20));
    await shoot(tester, '13-pair');
    await tap(tester, button(text.configPairButton));
    await see(tester, text.configPairPaired);

    // what happened is in the log
    await open(tester, '/config/security');
    await see(tester, '${text.securityPhones}: 2');
    expect(find.text(text.securityEvents[2]), findsNWidgets(2)); // paired
    await shoot(tester, '14-security');

    await tap(tester, button(text.securityFactory));
    await shoot(tester, '15-confirm');
    await tap(tester, find.widgetWithText(TextButton, text.ok));
    await see(tester, text.securityFactoryOk);
    expect(await Pairing.load(), isNull);
    await device.restarted();
    expect((await Device.status()).paired, isFalse);
  });

  testWidgets('leaving the sensor wizard switches control on again', (WidgetTester tester) async {
    await device.press();
    Device.fixedAddress = device.address;
    await Device.pair();
    await Api.control(Api.controlForm(enabled: true));
    await open(tester, '/config/sensor');
    await tap(tester, button(text.doContinue));
    await see(tester, text.configSensorDIP);
    expect(await setting('enabled'), 'false');
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    expect(await setting('enabled'), 'true');
  });

  testWidgets('every page, in German and with large letters', (WidgetTester tester) async {
    await device.press();
    Device.fixedAddress = device.address;
    await Device.pair();
    final MyLocalizations german = MyLocalizations(const Locale('de'));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await open(tester, '/', locale: const Locale('de'));
    await tap(tester, find.byIcon(Icons.menu));
    await shoot(tester, 'de-menu');
    await tap(tester, find.text(german.routes['/legal/licenses']!));
    await see(tester, 'Powered by Flutter'); // tests get no licence texts to list
    await shoot(tester, 'de-licenses');

    for (final String route in [
      '/',
      '/about',
      '/config',
      '/config/mqtt',
      '/config/pair',
      '/config/security',
      '/config/sensor',
      '/config/wifi', //
      '/control', '/debug', '/debug/listen', '/debug/query', '/feedback',
    ]) {
      await open(tester, route, locale: const Locale('de'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull, reason: route);
      expect(find.widgetWithText(AppBar, german.routes[route]!), findsOneWidget);
      await shoot(tester, 'de${route.replaceAll('/', '-')}');
    }
  });
}
