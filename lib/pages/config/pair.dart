import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/main.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:flutter/material.dart';

/// Pairs the app with the device. The device only issues its key while its
/// pairing window is open, which requires a long press on the device button
/// (physical presence); see docs/PROTOCOL.md in the firmware repository.
class MyConfigPairPage extends StatefulWidget {
  MyConfigPairPage({Key key}) : super(key: key);

  @override
  _MyConfigPairPageState createState() => _MyConfigPairPageState();
}

class _MyConfigPairPageState extends MyState<MyConfigPairPage> {
  bool paired = false;
  bool windowOpen; // null: device not reachable
  bool busy = false;

  @override
  void initState() {
    super.initState();

    periodicSafe(Duration(seconds: 1), () async {
      final bool open = await Api.pairingWindowOpen();
      final bool isPaired = await StcAuth.load() != null;

      setState(() {
        windowOpen = open;
        paired = isPaired;
      });

      return mounted;
    });
  }

  void _onPair() async {
    if (busy) {
      return;
    }

    indicateNull();
    busy = true;

    final bool success = await indicateSuccess(Api.pair());
    busy = false;

    toast(success ? locale().configPairOk : locale().configPairFail);

    if (success) {
      await MyAppState.saveDebugQuery();
    }
  }

  void _onForget() async {
    if (!await MyApp.confirm(context, locale().configPairForgetConfirm)) {
      return;
    }

    await Api.forgetPairing();
    toast(locale().configPairForgotten);
  }

  String _status() {
    if (windowOpen == null) {
      return locale().configPairUnreachable;
    }

    return windowOpen ? locale().configPairOpen : locale().configPairClosed;
  }

  @override
  Widget build(final BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(30.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(locale().configPairIntro),
          const SizedBox(height: 30.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(paired ? Icons.lock : Icons.lock_open),
              const SizedBox(width: 10.0),
              Flexible(child: Text(_status(), style: TextStyle(fontWeight: FontWeight.bold))),
            ],
          ),
          const SizedBox(height: 30.0),
          OutlineButton(
            borderSide: const BorderSide(),
            onPressed: windowOpen == true && !busy ? _onPair : null,
            child: Text(locale().configPairButton),
          ),
          const SizedBox(height: 15.0),
          OutlineButton(
            borderSide: const BorderSide(),
            onPressed: paired ? _onForget : null,
            child: Text(locale().configPairForget),
          ),
        ],
      ),
    );
  }
}
