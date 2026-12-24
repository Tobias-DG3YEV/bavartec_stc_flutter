import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:material_ui/material_ui.dart';

class MyListenPage extends StatefulWidget {
  const MyListenPage({super.key});

  @override
  State<MyListenPage> createState() => _MyListenPageState();
}

class _MyListenPageState extends MyState<MyListenPage> {
  String? text;
  bool running = false;

  void _onStart() {
    setState(() => running = true);

    // the device allows 32 calls in 10 seconds
    poll(const Duration(seconds: 1), () async {
      final Map<String, String>? data = await attempt(Api.debugListen);

      setState(() {
        running = running && data != null;
        text = data == null ? text : formatQueryString(data);
      });

      return running;
    });
  }

  void _onStop() {
    stopPolling();
    indicateNull();
    setState(() => running = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(text ?? '...'),
        const SizedBox(height: 30.0),
        OutlinedButton(onPressed: running ? _onStop : _onStart, child: Text(running ? locale().stop : locale().start)),
      ],
    );
  }
}
