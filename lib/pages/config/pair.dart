import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:material_ui/material_ui.dart';

/// Pairs this phone with a device that is on the same network already. The device
/// only agrees while its pairing window is open, which takes a long press on its
/// button; see docs/PROTOCOL.md in the firmware repository.
class MyConfigPairPage extends StatefulWidget {
  const MyConfigPairPage({super.key});

  @override
  State<MyConfigPairPage> createState() => _MyConfigPairPageState();
}

class _MyConfigPairPageState extends MyState<MyConfigPairPage> {
  bool paired = false;
  bool open = false;
  Problem? problem;
  bool busy = false;

  @override
  void initState() {
    super.initState();

    poll(const Duration(seconds: 2), () async {
      DeviceStatus? status;
      Problem? problem;

      try {
        status = await Device.status();
      } on StcException catch (e) {
        problem = e.problem;
      }

      final bool paired = await Pairing.load() != null;

      setState(() {
        open = status?.open ?? false;
        this.problem = problem;
        this.paired = paired;
      });
      return true;
    });
  }

  Future<void> _onPair() async {
    setState(() => busy = true);

    if (await succeeds(Device.pair)) {
      Monitor.instance.ownChange();
      setState(() {
        open = false; // the device closed it
        paired = true;
      });
      toast(locale().configPairOk);
    }

    setState(() => busy = false);
  }

  Future<void> _onForget() async {
    if (!await confirm(context, locale().configPairForgetConfirm)) {
      return;
    }

    // if the device is not there, or knows this phone no longer, the key still goes
    await succeeds(Api.forget, quiet: true);
    await Pairing.save(null);
    Monitor.instance.ownChange();
    setState(() => paired = false);
    toast(locale().configPairForgotten);
  }

  String _state() {
    if (problem case final Problem problem) {
      return locale().problem(problem);
    }

    if (open) {
      return locale().configPairOpen;
    }

    return paired ? locale().configPairPaired : locale().configPairClosed;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(locale().configPairIntro),
        const SizedBox(height: 30.0),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(paired ? Icons.lock : Icons.lock_open),
            const SizedBox(width: 10.0),
            Flexible(
              child: Text(_state(), style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 30.0),
        OutlinedButton(onPressed: open && !busy ? _onPair : null, child: Text(locale().configPairButton)),
        const SizedBox(height: 15.0),
        OutlinedButton(onPressed: paired && !busy ? _onForget : null, child: Text(locale().configPairForget)),
      ],
    );
  }
}
