import 'dart:async';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/components/password.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:bavartec_stc/setup.dart';
import 'package:material_ui/material_ui.dart';

enum _Step { intro, manual, waiting, scanning, networks, connecting, done }

/// Brings the device into the user's Wi-Fi.
///
/// A new device is reached over its own network, "STC-Setup-XXYY", which it opens
/// when its button is held. One that is in reach already is told directly. The
/// device itself lists the networks, so the app needs no location permission.
class MyConfigWifiPage extends StatefulWidget {
  const MyConfigWifiPage({super.key});

  @override
  State<MyConfigWifiPage> createState() => _MyConfigWifiPageState();
}

class _MyConfigWifiPageState extends MyState<MyConfigWifiPage> {
  static const Duration _pause = Duration(seconds: 2);

  final TextEditingController ssidController = TextEditingController();
  final TextEditingController passController = TextEditingController();

  _Step step = _Step.intro;

  /// What went wrong in the step before, or what the user has to do now.
  String? message;

  List<WifiNetwork> networks = const [];
  String? ssid; // null: another one, typed in by hand
  bool inSetupNetwork = false;

  @override
  void initState() {
    super.initState();
    unawaited(_onLoad());
  }

  @override
  void dispose() {
    unawaited(_leaveSetup());
    Monitor.instance.held = false;
    ssidController.dispose();
    passController.dispose();
    super.dispose();
  }

  void _go(_Step step, [String? message]) {
    setState(() {
      this.step = step;
      this.message = message;
    });
  }

  /// Skips the introduction if this phone can already talk to the device.
  Future<void> _onLoad() async {
    if (Monitor.instance.device == Light.green && await Pairing.load() != null) {
      if (await succeeds(Api.wifiStatus, quiet: true) && mounted) {
        _scan();
      }
    }
  }

  Future<void> _onJoin() async {
    Monitor.instance.held = true;
    inSetupNetwork = true;
    Device.fixedAddress = Device.setupAddress;
    _go(_Step.waiting);

    final JoinResult result = await SetupNetwork.join();

    if (!mounted) {
      return;
    }

    switch (result) {
      case JoinResult.joined:
        break;
      case JoinResult.unavailable:
        _go(_Step.manual);
      case JoinResult.denied:
        _go(_Step.manual, locale().configWifiDenied);
      case JoinResult.failed:
        _go(_Step.manual, locale().configWifiFailed);
    }

    if (result != JoinResult.joined) {
      await SetupNetwork.useWifi();
    }

    _waitForDevice();
  }

  void _waitForDevice() {
    final DateTime start = DateTime.now();

    poll(_pause, () async {
      try {
        final DeviceStatus status = await Device.status();

        if (await _paired(status)) {
          setState(() => message = null);
          _scan();
          return false;
        }

        // the window for new phones closes before the network does
        setState(() => message = locale().problem(Problem.pairingClosed));
      } on StcException catch (e) {
        if (e.problem == Problem.tooOld) {
          _go(_Step.intro, locale().problem(e.problem));
          return false;
        }

        if (step == _Step.waiting && DateTime.now().difference(start) > const Duration(seconds: 40)) {
          _go(_Step.manual, locale().configWifiFailed);
          await SetupNetwork.useWifi();
        }
      }

      return true;
    });
  }

  Future<bool> _paired(DeviceStatus status) async {
    if (status.paired && await Pairing.load() != null) {
      try {
        await Api.wifiStatus();
        return true;
      } on StcException catch (e) {
        if (e.problem != Problem.unpaired) {
          rethrow;
        }

        // the device was reset, or it is another one
        await Pairing.save(null);
      }
    }

    if (!status.open) {
      return false;
    }

    await Device.pair();
    return true;
  }

  void _scan() {
    _go(_Step.scanning, message);

    poll(_pause, () async {
      try {
        final List<WifiNetwork>? found = await Api.wifiScan();

        if (found == null) {
          return true;
        }

        setState(() {
          networks = found;
          ssid = found.any((WifiNetwork n) => n.ssid == ssid) ? ssid : found.firstOrNull?.ssid;
          step = _Step.networks;
        });
        return false;
      } on StcException catch (e) {
        setState(() => message = locale().problem(e.problem));
        return e.problem == Problem.notFound; // phones lose this network now and then
      }
    });
  }

  Future<void> _onSubmit() async {
    final String name = ssid ?? ssidController.text;

    if (!await succeeds(() => Api.configWifi(name, passController.text))) {
      return;
    }

    _go(_Step.connecting);
    _waitForWifi();
  }

  void _waitForWifi() {
    final DateTime start = DateTime.now();

    poll(_pause, () async {
      final Duration waited = DateTime.now().difference(start);

      try {
        switch (await Api.wifiStatus()) {
          case 'connected':
            await _finish();
            return false;
          case 'refused':
            _scan();
            setState(() => message = locale().configWifiRefused);
            return false;
          case 'notfound':
            _scan();
            setState(() => message = locale().configWifiNotfound);
            return false;
        }
      } on StcException {
        // Its network moves to the channel of the new one, where phones lose it.
        // Then the device turns up in the user's network.
        if (waited > const Duration(seconds: 20)) {
          await _leaveSetup();
          Device.forgetAddress();
        }
      }

      if (waited > const Duration(seconds: 90)) {
        _go(_Step.intro, locale().configWifiTimeout);
        return false;
      }

      return true;
    });
  }

  Future<void> _finish() async {
    try {
      await Api.control(const {}); // tells it the time zone
    } on StcException {
      // sent again with the first change of the schedule
    }

    await _leaveSetup();
    Monitor.instance
      ..ownChange()
      ..held = false;
    passController.clear();
    indicate(Light.green);
    _go(_Step.done);
  }

  Future<void> _leaveSetup() async {
    if (inSetupNetwork) {
      inSetupNetwork = false;
      Device.fixedAddress = null;
      Device.forgetAddress();
      await SetupNetwork.leave();
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? message = this.message;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 20.0),
            child: Text(message, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ...switch (step) {
          _Step.intro => <Widget>[
            Text(locale().configWifiIntro),
            const SizedBox(height: 30.0),
            _button(locale().configWifiJoin, _onJoin),
          ],
          _Step.manual => <Widget>[Text(locale().configWifiManual), ..._progress(locale().configWifiWaiting)],
          _Step.waiting => _progress(locale().configWifiWaiting),
          _Step.scanning => _progress(locale().configWifiScanning),
          _Step.networks => _networks(),
          _Step.connecting => _progress(locale().configWifiConnecting),
          _Step.done => <Widget>[
            Text(locale().configWifiOk, textAlign: TextAlign.center),
            const SizedBox(height: 30.0),
            _button(locale().doContinue, () {
              Navigator.of(context).pop();
              unawaited(Navigator.of(context).pushNamed('/config/sensor'));
            }),
          ],
        },
      ],
    );
  }

  Widget _button(String text, VoidCallback? onPressed) {
    return Center(
      child: OutlinedButton(onPressed: onPressed, child: Text(text)),
    );
  }

  List<Widget> _progress(String text) {
    return <Widget>[
      const SizedBox(height: 30.0),
      const Center(child: CircularProgressIndicator()),
      const SizedBox(height: 30.0),
      Text(text, textAlign: TextAlign.center),
    ];
  }

  List<Widget> _networks() {
    final WifiNetwork? network = networks.where((WifiNetwork n) => n.ssid == ssid).firstOrNull;
    final bool secured = network?.secured ?? true;

    return <Widget>[
      Text(locale().configWifiChoose),
      RadioGroup<String?>(
        groupValue: ssid,
        onChanged: (String? value) => setState(() => ssid = value),
        child: Column(
          children: <Widget>[
            for (final WifiNetwork network in networks)
              RadioListTile<String?>(
                value: network.ssid,
                title: Text(network.ssid),
                secondary: Icon(network.secured ? Icons.wifi_password : Icons.wifi),
              ),
            RadioListTile<String?>(value: null, title: Text(locale().configWifiOther)),
          ],
        ),
      ),
      const SizedBox(height: 10.0),
      if (ssid == null)
        Padding(
          padding: const EdgeInsets.only(bottom: 15.0),
          child: TextField(
            controller: ssidController,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(labelText: locale().ssid, border: const OutlineInputBorder()),
          ),
        ),
      if (secured) PasswordField(controller: passController),
      const SizedBox(height: 20.0),
      ListenableBuilder(
        listenable: Listenable.merge([ssidController, passController]),
        builder: (BuildContext context, Widget? _) {
          final bool complete = ssid == null
              ? ssidController.text.isNotEmpty
              : !secured || passController.text.isNotEmpty;

          return Wrap(
            alignment: WrapAlignment.center,
            spacing: 20.0,
            runSpacing: 10.0,
            children: <Widget>[
              OutlinedButton(onPressed: complete ? _onSubmit : null, child: Text(locale().submit)),
              OutlinedButton(onPressed: _scan, child: Text(locale().refresh)),
            ],
          );
        },
      ),
    ];
  }
}
