import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/dip.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<String> sensors = <String>[
  'UNKNOWN',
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

class MyConfigSensorPage extends StatefulWidget {
  MyConfigSensorPage({Key key}) : super(key: key);

  @override
  _MyConfigSensorPageState createState() => _MyConfigSensorPageState();
}

class _MyConfigSensorPageState extends MyState<MyConfigSensorPage> {
  String sensor;
  Widget stateChild;

  void _onLoad() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String sensor = prefs.getString('/config/sensor/sensor');

    if (sensor == null || sensor == 'UNKNOWN') {
      setState(() {
        stateChild = _MyConfigSensorPageStart(
          onStateChanged: _onStateChanged,
        );
      });
      return;
    }

    setState(() {
      this.sensor = sensor;
      stateChild = _MyConfigSensorPageEnd(
        sensor: sensor,
        onStateChanged: _onStateChanged,
      );
    });
  }

  void _onStateChanged(final Widget stateChild) {
    setState(() {
      this.stateChild = stateChild;
    });
  }

  @override
  void initState() {
    super.initState();
    _onLoad();
  }

  @override
  Widget build(final BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40.0),
      child: this.stateChild,
    );
  }
}

class _MyConfigSensorPageStart extends StatefulWidget {
  _MyConfigSensorPageStart({
    @required this.onStateChanged,
  });

  final StateCallback onStateChanged;

  @override
  _MyConfigSensorPageStartState createState() => _MyConfigSensorPageStartState();
}

class _MyConfigSensorPageStartState extends MyState<_MyConfigSensorPageStart> {
  @override
  Widget build(final BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(locale().configSensorStart),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 30.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300.0),
            child: Image.asset(
              'assets/manual/dip/zero.png',
              alignment: Alignment.center,
              repeat: ImageRepeat.noRepeat,
              matchTextDirection: false,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: OutlineButton(
            borderSide: const BorderSide(),
            onPressed: () async {
              await Api.control(enabled: false);
              widget.onStateChanged(
                _MyConfigSensorPageLoop(
                  onStateChanged: widget.onStateChanged,
                ),
              );
            },
            child: Text(locale().doContinue),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: OutlineButton(
            borderSide: const BorderSide(),
            onPressed: () {
              widget.onStateChanged(
                _MyConfigSensorPageX(
                  onStateChanged: widget.onStateChanged,
                ),
              );
            },
            child: Text(locale().advanced),
          ),
        ),
      ],
    );
  }
}

class _MyConfigSensorPageLoop extends StatefulWidget {
  _MyConfigSensorPageLoop({
    @required this.onStateChanged,
  });

  final StateCallback onStateChanged;

  @override
  _MyConfigSensorPageLoopState createState() => _MyConfigSensorPageLoopState();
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

  Map<String, String> result; // device answer for the accepted measurement
  bool started = false; // the first measurement needs an explicit tap: nothing can verify it
  bool confirmNext = false;
  bool failed = false;
  int waited = 0;

  double outdoor;
  String selection;

  void _onStart() {
    setState(() {
      started = true;
    });

    periodicSafe(Duration(milliseconds: 1500), _poll);
  }

  // Polls until the tracker accepts a measurement. The first poll is confirmed by
  // the user's tap; later ones are accepted once the voltage shows the switches moved.
  Future<bool> _poll() async {
    if (!mounted || result != null) {
      return false;
    }

    final String data = await indicateResult(Api.configInput(tracker.assumed));

    if (!mounted) {
      return false;
    }

    final Map<String, String> map = data == null ? null : Uri.splitQueryString(data);
    final double r = map == null ? null : double.tryParse(map['value'] ?? '');
    final String recommended = map == null ? null : map['type'];

    if (r == null || !dipTypes.contains(recommended)) {
      setState(() {
        failed = true;
      });
      return true;
    }

    final bool confirmed = confirmNext;
    confirmNext = false;

    final DipState state = tracker.feed(r, recommended, confirmed: confirmed);

    setState(() {
      failed = false;
      waited = state == DipState.waiting ? waited + 1 : 0;

      if (state == DipState.done) {
        result = map;
      }
    });

    return state != DipState.done;
  }

  List<_Candidate> _rank(final Map<String, String> data, final double outdoor) {
    final List<_Candidate> list = <_Candidate>[];

    data.forEach((final String name, final String value) {
      final double kelvin = double.tryParse(value);

      if (name == 'value' || name == 'type' || kelvin == null || kelvin.isNaN || kelvin.isInfinite) {
        return;
      }

      final double temperature = kelvin - KELVIN;
      list.add(_Candidate(name, temperature, (temperature - outdoor).abs(), sensorInput[name] == tracker.assumed));
    });

    // a sensor that is normally wired for this jumper setting wins a near tie
    list.sort((final _Candidate a, final _Candidate b) {
      return (a.error - (a.natural ? 0.5 : 0.0)).compareTo(b.error - (b.natural ? 0.5 : 0.0));
    });

    return list.where((final _Candidate c) => c.error <= 6.0).take(3).toList(growable: false);
  }

  void _onOutdoorChanged(final String text) {
    final double value = double.tryParse(text.replaceAll(',', '.'));
    String preselect;

    if (value != null) {
      final List<_Candidate> ranked = _rank(result, value);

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
  Widget build(final BuildContext context) {
    if (result != null) {
      return _buildChoose();
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(locale().configSensorDIP),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 30.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300.0),
            child: Image.asset(
              'assets/manual/dip/${tracker.assumed}X.png',
              alignment: Alignment.center,
              repeat: ImageRepeat.noRepeat,
              matchTextDirection: false,
            ),
          ),
        ),
        if (!started)
          OutlineButton(
            borderSide: const BorderSide(),
            onPressed: _onStart,
            child: Text(locale().done),
          )
        else ...<Widget>[
          if (failed)
            Text(locale().errorConnectionFailed)
          else if (tracker.state == DipState.inconsistent)
            Text(locale().configSensorMismatch)
          else
            Text(locale().configSensorWaiting),
          const SizedBox(height: 15.0),
          CircularProgressIndicator(),
          // Some steps cannot be detected automatically (the ADC stays saturated);
          // after a few seconds the user can confirm by hand, as before.
          if (waited >= 3)
            Padding(
              padding: const EdgeInsets.only(top: 15.0),
              child: OutlineButton(
                borderSide: const BorderSide(),
                onPressed: () {
                  confirmNext = true;
                },
                child: Text(locale().configSensorSet),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildChoose() {
    final List<_Candidate> ranked = outdoor == null ? <_Candidate>[] : _rank(result, outdoor);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(locale().configSensorChoose),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200.0),
            child: TextField(
              controller: outdoorController,
              keyboardType: TextInputType.numberWithOptions(signed: true, decimal: true),
              decoration: InputDecoration(labelText: locale().configSensorOutdoor),
              onChanged: _onOutdoorChanged,
              textAlign: TextAlign.center,
            ),
          ),
        ),
        if (outdoor != null && ranked.isEmpty) Text(locale().configSensorNoMatch),
        if (ranked.length > 1) Text(locale().configSensorAmbiguous),
        for (final _Candidate c in ranked)
          RadioListTile<String>(
            value: c.name,
            groupValue: selection,
            onChanged: (final String name) {
              setState(() {
                selection = name;
              });
            },
            title: Text('${c.name}  ${c.temperature.toStringAsFixed(1)}°C'),
            subtitle: Text('Δ ${c.error.toStringAsFixed(1)} K'),
          ),
        const SizedBox(height: 15.0),
        OutlineButton(
          borderSide: const BorderSide(),
          onPressed: selection == null
              ? null
              : () async {
                  final String sensor = selection;
                  final SharedPreferences prefs = await SharedPreferences.getInstance();
                  prefs.setString('/config/sensor/sensor', sensor);
                  widget.onStateChanged(
                    _MyConfigSensorPageEnd(
                      sensor: sensor,
                      outdoor: outdoor,
                      onStateChanged: widget.onStateChanged,
                    ),
                  );
                },
          child: Text(locale().doContinue),
        ),
      ],
    );
  }
}

class _MyConfigSensorPageEnd extends StatefulWidget {
  _MyConfigSensorPageEnd({
    @required this.sensor,
    @required this.onStateChanged,
    this.outdoor,
  });

  final String sensor;
  final StateCallback onStateChanged;

  /// Outside temperature the user read off the heater; null when the sensor was picked by hand.
  final double outdoor;

  @override
  _MyConfigSensorPageEndState createState() => _MyConfigSensorPageEndState();
}

class _MyConfigSensorPageEndState extends MyState<_MyConfigSensorPageEnd> {
  Future<String> future;
  bool verified = false;
  bool verifyGaveUp = false;

  @override
  void initState() {
    super.initState();
    future = indicateResult(Api.configSensor(widget.sensor));
    future.then(_verify);
  }

  // Final safety net for the whole wizard: with the switches now at the setting this
  // sensor needs, a fresh measurement must give the temperature the user read off the
  // heater. A wrong jumper earlier on, or a wrong one now, shows up as a large deviation.
  void _verify(final String dip) {
    if (dip == null || widget.outdoor == null) {
      return;
    }

    int attempts = 0;

    periodicSafe(Duration(seconds: 2), () async {
      final String data = await Api.configInput(dip);

      if (!mounted) {
        return false;
      }

      final double kelvin = data == null ? null : double.tryParse(Uri.splitQueryString(data)[widget.sensor] ?? '');

      if (kelvin != null && ((kelvin - KELVIN) - widget.outdoor).abs() <= 3.0) {
        setState(() {
          verified = true;
        });
        return false;
      }

      // each probe switches the relay; stop after about 90 seconds
      if (++attempts >= 45) {
        setState(() {
          verifyGaveUp = true;
        });
        return false;
      }

      return true;
    });
  }

  @override
  Widget build(final BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text.rich(
          TextSpan(
            children: <TextSpan>[
              TextSpan(text: locale().configSensorRecognized[0]),
              TextSpan(text: widget.sensor, style: TextStyle(fontWeight: FontWeight.bold)),
              TextSpan(text: locale().configSensorRecognized[1]),
            ],
          ),
        ),
        Text(locale().configSensorDIP),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 30.0),
          child: FutureBuilder<String>(
            future: future,
            builder: (final BuildContext context, final AsyncSnapshot<String> snap) {
              if (snap.connectionState != ConnectionState.done) {
                return CircularProgressIndicator();
              }

              if (!snap.hasData || snap.data == null) {
                return Text(locale().errorConnectionFailed);
              }

              final String dip = snap.data;
              return ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300.0),
                child: Image.asset(
                  'assets/manual/dip/$dip.png',
                  alignment: Alignment.center,
                  repeat: ImageRepeat.noRepeat,
                  matchTextDirection: false,
                ),
              );
            },
          ),
        ),
        if (widget.outdoor != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 15.0),
            child: Text(
              verified
                  ? locale().configSensorVerified
                  : verifyGaveUp ? locale().configSensorVerifyFail : locale().configSensorVerifying,
              style: TextStyle(fontWeight: verified || verifyGaveUp ? FontWeight.bold : FontWeight.normal),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: OutlineButton(
                borderSide: const BorderSide(),
                onPressed: () {
                  widget.onStateChanged(
                    _MyConfigSensorPageStart(
                      onStateChanged: widget.onStateChanged,
                    ),
                  );
                },
                child: Text(locale().again),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: OutlineButton(
                borderSide: const BorderSide(),
                onPressed: () {
                  Api.control(enabled: true);
                  navigate('/');
                },
                child: Text(locale().finish),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MyConfigSensorPageX extends StatefulWidget {
  _MyConfigSensorPageX({
    @required this.onStateChanged,
  });

  final StateCallback onStateChanged;

  @override
  _MyConfigSensorPageXState createState() => _MyConfigSensorPageXState();
}

class _MyConfigSensorPageXState extends MyState<_MyConfigSensorPageX> {
  String sensor = 'UNKNOWN';

  void _onSubmit() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setString('/config/sensor/sensor', sensor);
    widget.onStateChanged(
      _MyConfigSensorPageEnd(
        sensor: sensor,
        onStateChanged: widget.onStateChanged,
      ),
    );
  }

  @override
  Widget build(final BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          locale().sensor,
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: dropdown(
            sensor,
            sensors,
            onChanged: (final String sensor) {
              indicateNull();
              setState(() {
                this.sensor = sensor;
              });
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: OutlineButton(
            borderSide: const BorderSide(),
            onPressed: _onSubmit,
            child: Text(locale().submit),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: OutlineButton(
            borderSide: const BorderSide(),
            onPressed: () {
              widget.onStateChanged(
                _MyConfigSensorPageStart(
                  onStateChanged: widget.onStateChanged,
                ),
              );
            },
            child: Text(locale().back),
          ),
        ),
      ],
    );
  }
}
