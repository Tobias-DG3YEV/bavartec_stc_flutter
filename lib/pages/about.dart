import 'dart:async';

import 'package:bavartec_stc/common.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MyAboutPage extends StatefulWidget {
  const MyAboutPage({super.key});

  @override
  State<MyAboutPage> createState() => _MyAboutPageState();
}

class _MyAboutPageState extends MyState<MyAboutPage> {
  String? app;
  String? device;

  Future<void> _onLoad() async {
    final PackageInfo info = await PackageInfo.fromPlatform();
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    setState(() {
      app = '${info.version} (${info.buildNumber})';
      device = prefs.getString('/debug/query/version');
    });
  }

  @override
  void initState() {
    super.initState();
    unawaited(_onLoad());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(padding: const EdgeInsets.all(25.0), child: Image.asset('assets/logo.png', height: 120.0)),
        Container(
          padding: const EdgeInsets.all(10.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4.0),
            border: Border.all(color: Colors.grey),
          ),
          child: Text(locale().aboutContent),
        ),
        const SizedBox(height: 10.0),
        Text('${locale().aboutApp}: ${app ?? '...'}'),
        const SizedBox(height: 5.0),
        Text('${locale().aboutDevice}: ${device ?? locale().unknown}'),
      ],
    );
  }
}
