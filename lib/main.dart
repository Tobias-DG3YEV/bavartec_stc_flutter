import 'dart:async';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/components/indicator.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/i18n.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:bavartec_stc/pages/about.dart';
import 'package:bavartec_stc/pages/config/mqtt.dart';
import 'package:bavartec_stc/pages/config/pair.dart';
import 'package:bavartec_stc/pages/config/security.dart';
import 'package:bavartec_stc/pages/config/sensor.dart';
import 'package:bavartec_stc/pages/config/wifi.dart';
import 'package:bavartec_stc/pages/control.dart';
import 'package:bavartec_stc/pages/debug/listen.dart';
import 'package:bavartec_stc/pages/debug/query.dart';
import 'package:bavartec_stc/pages/feedback.dart';
import 'package:bavartec_stc/pages/index.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await SecureStore.prepare();
  } on Exception {
    // without a working keystore the app starts unpaired, and tries again next time
  }

  Monitor.instance.start();
  runApp(const MyApp());
}

Future<void> _confirmed(
  BuildContext context,
  String Function(MyLocalizations locale) question,
  Future<void> Function() action,
) async {
  final MyLocalizations locale = MyLocalizations.of(context);

  if (!await confirm(context, question(locale))) {
    return;
  }

  String text = locale.submitOk;

  try {
    await action();
  } on StcException catch (e) {
    text = locale.problem(e.problem);
  }

  if (context.mounted) {
    showToast(context, text);
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.initialRoute = '/'});

  final String initialRoute;

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = ColorScheme.fromSeed(seedColor: const Color(0xff00abfa));

    return MaterialApp(
      title: 'Smart Thermo Control',
      debugShowCheckedModeBanner: false, // it covers the status light
      theme: ThemeData(
        colorScheme: colors,
        appBarTheme: AppBarTheme(backgroundColor: colors.primary, foregroundColor: colors.onPrimary),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(minimumSize: const Size(128.0, 48.0)),
        ),
      ),
      localizationsDelegates: const [MyLocalizationsDelegate(), ...GlobalMaterialLocalizations.delegates],
      supportedLocales: supportedLocales,
      navigatorKey: navigatorKey,
      initialRoute: initialRoute,
      onGenerateRoute: (RouteSettings settings) {
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) => MyPage(route: settings.name!),
        );
      },
      builder: (BuildContext context, Widget? child) => _Hints(child: child!),
    );
  }
}

/// Shows what the monitor found out, on whatever page the user is.
class _Hints extends StatefulWidget {
  const _Hints({required this.child});

  final Widget child;

  @override
  State<_Hints> createState() => _HintsState();
}

class _HintsState extends State<_Hints> {
  void _show() {
    final Monitor monitor = Monitor.instance;
    final MyLocalizations locale = MyLocalizations.of(context);

    if (monitor.hint case final Problem problem) {
      monitor.hint = null;
      showToast(context, locale.problem(problem));
    } else if (monitor.newEvents) {
      monitor.newEvents = false;
      showToast(
        context,
        locale.securityNew,
        action: locale.securityShow,
        onAction: () => MyApp.navigatorKey.currentState?.pushNamed('/config/security'),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    Monitor.instance.addListener(_show);
  }

  @override
  void dispose() {
    Monitor.instance.removeListener(_show);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class MyPage extends StatelessWidget {
  const MyPage({super.key, required this.route});

  final String route;

  @override
  Widget build(BuildContext context) {
    final MyLocalizations locale = MyLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(locale.routes[route]!), actions: const <Widget>[StatusLight()]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640.0), child: _pages[route]!(context)),
          ),
        ),
      ),
      // only here: elsewhere its button would take the place of the way back,
      // which iOS has nowhere else
      drawer: route == '/' ? _drawer(context, locale) : null,
    );
  }

  Widget _drawer(BuildContext context, MyLocalizations locale) {
    return Drawer(
      child: SafeArea(
        child: ListView(
          children: <Widget>[
            for (final MyIndex index in _menu)
              ListTile(
                title: Text(locale.routes[index.route]!),
                onTap: () {
                  Navigator.of(context).pop();
                  index.open(context);
                },
              ),
          ],
        ),
      ),
    );
  }
}

final List<MyIndex> _menu = [
  const MyIndex('/config'),
  const MyIndex('/control'),
  const MyIndex('/debug'),
  const MyIndex('/about'),
  const MyIndex('/feedback'),
  MyIndex('/legal/licenses', action: (BuildContext context) => showLicensePage(context: context)),
  MyIndex('/legal/privacy', action: (BuildContext context) => launchUrl(Uri.parse('https://www.bavartec.de/privacy/'))),
];

final Map<String, WidgetBuilder> _pages = {
  '/': (BuildContext context) => const MyIndexPage([MyIndex('/config'), MyIndex('/control'), MyIndex('/debug')]),
  '/about': (BuildContext context) => const MyAboutPage(),
  '/config': (BuildContext context) => const MyIndexPage([
    MyIndex('/config/wifi'),
    MyIndex('/config/pair'),
    MyIndex('/config/sensor'),
    MyIndex('/config/mqtt'),
    MyIndex('/config/security'),
  ]),
  '/config/mqtt': (BuildContext context) => const MyConfigMQTTPage(),
  '/config/pair': (BuildContext context) => const MyConfigPairPage(),
  '/config/security': (BuildContext context) => const MyConfigSecurityPage(),
  '/config/sensor': (BuildContext context) => const MyConfigSensorPage(),
  '/config/wifi': (BuildContext context) => const MyConfigWifiPage(),
  '/control': (BuildContext context) => const MyControlPage(),
  '/debug': (BuildContext context) => MyIndexPage([
    const MyIndex('/debug/listen'),
    const MyIndex('/debug/query'),
    MyIndex(
      '/restart',
      action: (BuildContext context) {
        return _confirmed(context, (MyLocalizations l) => l.confirmationRestart, Api.restart);
      },
    ),
    MyIndex(
      '/update',
      action: (BuildContext context) {
        return _confirmed(context, (MyLocalizations l) => l.confirmationUpdate, Api.update);
      },
    ),
  ]),
  '/debug/listen': (BuildContext context) => const MyListenPage(),
  '/debug/query': (BuildContext context) => const MyQueryPage(),
  '/feedback': (BuildContext context) => const MyFeedbackPage(),
};
