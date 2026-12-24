import 'dart:async';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/dip.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:material_ui/material_ui.dart';

const List<String> sensors = <String>[
  'NTC1K',
  'NTC2K',
  'NTC5K',
  'NTC10K',
  'NTC20K',
  'PT100',
  'PT500',
  'PT1000',
  'NI100',
  'NI500',
  'NI1000',
  'NI1000TK5000',
  'KTY1K',
  'KTY2K',
  'QAC31',
];

typedef StateCallback = void Function(Widget stateChild);

Widget _dipImage(String name) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 30.0),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 300.0),
      child: Image.asset('assets/manual/dip/$name.png', semanticLabel: name),
    ),
  );
}

class MyConfigSensorPage extends StatefulWidget {
  const MyConfigSensorPage({super.key});

  @override
  State<MyConfigSensorPage> createState() => _MyConfigSensorPageState();
}

class _MyConfigSensorPageState extends MyState<MyConfigSensorPage> {
  Widget? stateChild;

  /// The wizard switched control off while it measures; it must not stay off when
  /// the user leaves in between.
  bool suspended = false;

  Future<void> _onLoad() async {
    final Map<String, String>? device = await attempt(Api.debugQuery);
    final String? sensor = device?['sensor'];

    _onStateChanged(
      sensors.contains(sensor)
          ? _MyConfigSensorPageEnd(sensor: sensor!, stored: true, onStateChanged: _onStateChanged)
          : _MyConfigSensorPageStart(onStateChanged: _onStateChanged),
    );
  }

  void _onStateChanged(Widget stateChild) => setState(() => this.stateChild = stateChild);

  @override
  void initState() {
    super.initState();
    unawaited(_onLoad());
  }

  @override
  void dispose() {
    if (suspended) {
      unawaited(Api.control(Api.controlForm(enabled: true)).onError<StcException>((_, _) {}));
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) => stateChild ?? const Center(child: CircularProgressIndicator());
}

class _MyConfigSensorPageStart extends StatefulWidget {
  const _MyConfigSensorPageStart({required this.onStateChanged});

  final StateCallback onStateChanged;

  @override
  State<_MyConfigSensorPageStart> createState() => _MyConfigSensorPageStartState();
}

class _MyConfigSensorPageStartState extends MyState<_MyConfigSensorPageStart> {
  Future<void> _onContinue() async {
    final _MyConfigSensorPageState page = context.findAncestorStateOfType<_MyConfigSensorPageState>()!;
    final Map<String, String>? device = await attempt(Api.debugQuery);

    if (device == null || !await succeeds(() => Api.control(Api.controlForm(enabled: false)))) {
      return;
    }

    page.suspended = page.suspended || device['enabled'] == 'true';
    widget.onStateChanged(_MyConfigSensorPageLoop(onStateChanged: widget.onStateChanged));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(locale().configSensorStart),
        _dipImage('zero'),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: OutlinedButton(onPressed: _onContinue, child: Text(locale().doContinue)),
        ),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: OutlinedButton(
            onPressed: () => widget.onStateChanged(_MyConfigSensorPageX(onStateChanged: widget.onStateChanged)),
            child: Text(locale().advanced),
          ),
        ),
      ],
    );
  }
}

class _MyConfigSensorPageLoop extends StatefulWidget {
  const _MyConfigSensorPageLoop({required this.onStateChanged});

  final StateCallback onStateChanged;

  @override
  State<_MyConfigSensorPageLoop> createState() => _MyConfigSensorPageLoopState();
}

class _Candidate {
  _Candidate(this.name, this.temperature, this.error, this.natural);

  final String name;
  final double temperature; // degrees C the sensor would have at the measured resistance
  final double error; // distance to the temperature the user entered, K
  final bool natural; // this sensor is normally wired for the jumper setting that was measured
}

class _MyConfigSensorPageLoopState extends MyState<_MyConfigSensorPageLoop> {
  final DipTracker tracker = DipTracker();
  final TextEditingController outdoorController = TextEditingController();

  Map<String, String>? result; // device answer for the accepted measurement
  bool started = false; // the first measurement needs an explicit tap: nothing can verify it
  bool confirmNext = false;
  bool failed = false;
  int waited = 0;

  double? outdoor;
  String? selection;

  @override
  void dispose() {
    outdoorController.dispose();
    super.dispose();
  }

  void _onStart() {
    setState(() => started = true);
    poll(const Duration(milliseconds: 1500), _measure);
  }

  // Polls until the tracker accepts a measurement. The first poll is confirmed by
  // the user's tap; later ones are accepted once the voltage shows the switches moved.
  Future<bool> _measure() async {
    final Map<String, String>? data = await attempt(() => Api.configInput(tracker.assumed), quiet: true);
    final double? r = double.tryParse(data?['value'] ?? '');
    final String? recommended = data?['type'];

    if (data == null || r == null || !dipTypes.contains(recommended)) {
      setState(() => failed = true);
      return true;
    }

    final bool confirmed = confirmNext;
    confirmNext = false;

    final DipState state = tracker.feed(r, recommended!, confirmed: confirmed);

    setState(() {
      failed = false;
      waited = state == DipState.waiting ? waited + 1 : 0;

      if (state == DipState.done) {
        result = data;
      }
    });

    return state != DipState.done;
  }

  List<_Candidate> _rank(Map<String, String> data, double outdoor) {
    final List<_Candidate> list = <_Candidate>[];

    data.forEach((String name, String value) {
      final double? measured = double.tryParse(value);

      if (name == 'value' || name == 'type' || measured == null || !measured.isFinite) {
        return;
      }

      final double temperature = measured - kelvin;
      list.add(_Candidate(name, temperature, (temperature - outdoor).abs(), sensorInput[name] == tracker.assumed));
    });

    // a sensor that is normally wired for this jumper setting wins a near tie
    list.sort((_Candidate a, _Candidate b) {
      return (a.error - (a.natural ? 0.5 : 0.0)).compareTo(b.error - (b.natural ? 0.5 : 0.0));
    });

    return list.where((_Candidate c) => c.error <= 6.0).take(3).toList(growable: false);
  }

  void _onOutdoorChanged(String text) {
    final double? value = double.tryParse(text.replaceAll(',', '.'));
    String? preselect;

    if (value != null) {
      final List<_Candidate> ranked = _rank(result!, value);

      // preselect only when the answer is unambiguous
      if (ranked.isNotEmpty &&
          ranked[0].error <= 3.0 &&
          (ranked.length == 1 || ranked[1].error - ranked[0].error >= 2.0)) {
        preselect = ranked[0].name;
      }
    }

    setState(() {
      outdoor = value;
      selection = preselect;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (result != null) {
      return _buildChoose();
    }

    return Column(
      children: <Widget>[
        Text(locale().configSensorDIP),
        _dipImage('${tracker.assumed}X'),
        if (!started)
          OutlinedButton(onPressed: _onStart, child: Text(locale().done))
        else ...<Widget>[
          if (failed)
            Text(locale().problem(Problem.notFound))
          else if (tracker.state == DipState.inconsistent)
            Text(locale().configSensorMismatch)
          else
            Text(locale().configSensorWaiting),
          const SizedBox(height: 15.0),
          const CircularProgressIndicator(),
          // Some steps cannot be detected automatically (the ADC stays saturated);
          // after a few seconds the user can confirm by hand, as before.
          if (waited >= 3)
            Padding(
              padding: const EdgeInsets.only(top: 15.0),
              child: OutlinedButton(onPressed: () => confirmNext = true, child: Text(locale().configSensorSet)),
            ),
        ],
      ],
    );
  }

  Widget _buildChoose() {
    final double? outdoor = this.outdoor;
    final List<_Candidate> ranked = outdoor == null ? const [] : _rank(result!, outdoor);

    return Column(
      children: <Widget>[
        Text(locale().configSensorChoose),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320.0),
            child: TextField(
              controller: outdoorController,
              // iOS number pads have no minus sign
              keyboardType: TextInputType.text,
              decoration: InputDecoration(labelText: locale().configSensorOutdoor),
              onChanged: _onOutdoorChanged,
              textAlign: TextAlign.center,
            ),
          ),
        ),
        if (outdoor != null && ranked.isEmpty) Text(locale().configSensorNoMatch),
        if (ranked.length > 1) Text(locale().configSensorAmbiguous),
        RadioGroup<String>(
          groupValue: selection,
          onChanged: (String? name) => setState(() => selection = name),
          child: Column(
            children: <Widget>[
              for (final _Candidate c in ranked)
                RadioListTile<String>(
                  value: c.name,
                  title: Text('${c.name}  ${c.temperature.toStringAsFixed(1)} °C'),
                  subtitle: Text('Δ ${c.error.toStringAsFixed(1)} K'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 15.0),
        OutlinedButton(
          onPressed: selection == null
              ? null
              : () {
                  widget.onStateChanged(
                    _MyConfigSensorPageEnd(sensor: selection!, outdoor: outdoor, onStateChanged: widget.onStateChanged),
                  );
                },
          child: Text(locale().doContinue),
        ),
      ],
    );
  }
}

class _MyConfigSensorPageEnd extends StatefulWidget {
  const _MyConfigSensorPageEnd({required this.sensor, required this.onStateChanged, this.outdoor, this.stored = false});

  final String sensor;
  final StateCallback onStateChanged;

  /// Outside temperature the user read off the heater; null when the sensor was picked by hand.
  final double? outdoor;

  /// The device has this sensor already.
  final bool stored;

  @override
  State<_MyConfigSensorPageEnd> createState() => _MyConfigSensorPageEndState();
}

class _MyConfigSensorPageEndState extends MyState<_MyConfigSensorPageEnd> {
  /// Switch setting for the sensor, once the device has accepted it.
  String? dip;
  bool failed = false;
  bool verified = false;
  bool verifyGaveUp = false;

  @override
  void initState() {
    super.initState();

    if (widget.stored) {
      dip = sensorInput[widget.sensor];
    } else {
      unawaited(_onSubmit());
    }
  }

  Future<void> _onSubmit() async {
    setState(() => failed = false);

    final String? dip = await attempt(() => Api.configSensor(widget.sensor));

    if (dip != null) {
      Monitor.instance.ownChange();
    }

    setState(() {
      this.dip = dip;
      failed = dip == null;
    });

    if (dip != null && widget.outdoor != null) {
      _verify(dip, widget.outdoor!);
    }
  }

  // Final safety net for the whole wizard: with the switches now at the setting this
  // sensor needs, a fresh measurement must give the temperature the user read off the
  // heater. A wrong jumper earlier on, or a wrong one now, shows up as a large deviation.
  void _verify(String dip, double outdoor) {
    int attempts = 0;

    poll(const Duration(seconds: 2), () async {
      final Map<String, String>? data = await attempt(() => Api.configInput(dip), quiet: true);
      final double? measured = double.tryParse(data?[widget.sensor] ?? '');

      // each probe switches the relay; stop after about 90 seconds
      attempts++;

      setState(() {
        verified = measured != null && (measured - kelvin - outdoor).abs() <= 3.0;
        verifyGaveUp = !verified && attempts >= 45;
      });
      return !verified && !verifyGaveUp;
    });
  }

  Future<void> _onFinish() async {
    stopPolling();

    final _MyConfigSensorPageState page = context.findAncestorStateOfType<_MyConfigSensorPageState>()!;

    if (await succeeds(() => Api.control(Api.controlForm(enabled: true))) && mounted) {
      page.suspended = false;
      Navigator.of(context).popUntil((Route<void> route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? dip = this.dip;

    return Column(
      children: <Widget>[
        Text.rich(
          TextSpan(
            children: <TextSpan>[
              TextSpan(text: locale().configSensorRecognized[0]),
              TextSpan(
                text: widget.sensor,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              TextSpan(text: locale().configSensorRecognized[1]),
            ],
          ),
        ),
        if (dip != null) ...<Widget>[Text(locale().configSensorDIP), _dipImage(dip)] else if (failed)
          Padding(
            padding: const EdgeInsets.all(30.0),
            child: OutlinedButton(onPressed: _onSubmit, child: Text(locale().refresh)),
          )
        else
          const Padding(padding: EdgeInsets.all(30.0), child: CircularProgressIndicator()),
        if (dip != null && widget.outdoor != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 15.0),
            child: Text(
              verified
                  ? locale().configSensorVerified
                  : verifyGaveUp
                  ? locale().configSensorVerifyFail
                  : locale().configSensorVerifying,
              style: TextStyle(fontWeight: verified || verifyGaveUp ? FontWeight.bold : FontWeight.normal),
            ),
          ),
        Wrap(
          spacing: 20.0,
          runSpacing: 10.0,
          children: <Widget>[
            OutlinedButton(
              onPressed: () => widget.onStateChanged(_MyConfigSensorPageStart(onStateChanged: widget.onStateChanged)),
              child: Text(locale().again),
            ),
            OutlinedButton(onPressed: dip == null ? null : _onFinish, child: Text(locale().finish)),
          ],
        ),
      ],
    );
  }
}

/// The user knows the sensor.
class _MyConfigSensorPageX extends StatefulWidget {
  const _MyConfigSensorPageX({required this.onStateChanged});

  final StateCallback onStateChanged;

  @override
  State<_MyConfigSensorPageX> createState() => _MyConfigSensorPageXState();
}

class _MyConfigSensorPageXState extends MyState<_MyConfigSensorPageX> {
  String? sensor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(locale().sensor, style: const TextStyle(fontWeight: FontWeight.bold)),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: DropdownButton<String>(
            value: sensor,
            hint: Text(locale().unknown),
            items: [for (final String name in sensors) DropdownMenuItem<String>(value: name, child: Text(name))],
            onChanged: (String? sensor) => setState(() => this.sensor = sensor),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: OutlinedButton(
            onPressed: sensor == null
                ? null
                : () {
                    widget.onStateChanged(
                      _MyConfigSensorPageEnd(sensor: sensor!, onStateChanged: widget.onStateChanged),
                    );
                  },
            child: Text(locale().submit),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: OutlinedButton(
            onPressed: () => widget.onStateChanged(_MyConfigSensorPageStart(onStateChanged: widget.onStateChanged)),
            child: Text(locale().back),
          ),
        ),
      ],
    );
  }
}
