import 'dart:async';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/components/control/bigslider.dart';
import 'package:bavartec_stc/components/control/weekslider.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:bavartec_stc/mqtt.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _keyH = '/control/valueH';
const String _keyL = '/control/valueL';
const String _keyWeek = '/control/weekly';

const double _min = 12.0;
const double _max = 28.0;

class MyControlPage extends StatefulWidget {
  const MyControlPage({super.key});

  @override
  State<MyControlPage> createState() => _MyControlPageState();
}

class _MyControlPageState extends MyState<MyControlPage> {
  double currentValueH = 22.0;
  double currentValueL = 18.0;
  double newValueH = 22.0;
  double newValueL = 18.0;

  List<List<bool>> weekly = parseWeekly(weeklyDefault);

  bool touched = false;
  bool busy = false;

  Future<void> _onLoad() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String>? weekly = prefs.getStringList(_keyWeek);

    setState(() {
      _show(prefs.getDouble(_keyH), prefs.getDouble(_keyL));
      this.weekly = weekly == null ? this.weekly : parseWeekly(weekly);
    });

    // another phone may have changed them since
    try {
      final Map<String, String> device = await Api.debugQuery();
      setState(() => _show(_celsius(device['controlValue']), _celsius(device['nightValue'])));
    } on StcException {
      // away from home: the last values that this phone sent
    }
  }

  static double? _celsius(String? value) {
    final double? parsed = double.tryParse(value ?? '');
    return parsed == null || parsed.isNaN ? null : (parsed - kelvin).clamp(_min, _max);
  }

  /// Does not touch what the user has set in the meantime.
  void _show(double? valueH, double? valueL) {
    currentValueH = valueH ?? currentValueH;
    currentValueL = valueL ?? currentValueL;

    if (!touched) {
      newValueH = currentValueH;
      newValueL = currentValueL;
    }
  }

  Future<void> _onSave() async {
    final double valueH = newValueH;
    final double valueL = newValueL;
    final List<String> week = printWeekly(weekly);

    setState(() => busy = true);

    final String? result = await attempt(() => _send(valueH, valueL, week));

    if (result != null) {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_keyH, valueH);
      await prefs.setDouble(_keyL, valueL);
      await prefs.setStringList(_keyWeek, week);

      setState(() {
        currentValueH = valueH;
        currentValueL = valueL;
        touched = false;
      });
      toast(result);
    }

    setState(() => busy = false);
  }

  /// Directly if the device is in reach, otherwise over the broker. Returns the
  /// message for the user.
  Future<String> _send(double valueH, double valueL, List<String> week) async {
    final String local = locale().submitOkLocal;
    final String remote = locale().submitOkRemote;
    final Map<String, String> form = Api.controlForm(
      enabled: true,
      controlValue: valueH,
      nightValue: valueL,
      weekly: week,
    );

    // looking for a device that is not there takes a while
    if (Monitor.instance.device == Light.red && MQTT.connected()) {
      await MQTT.publish(form);
      return remote;
    }

    try {
      await Api.control(form);
      return local;
    } on StcException catch (e) {
      if (e.problem != Problem.notFound) {
        rethrow;
      }
    }

    await MQTT.publish(form);
    return remote;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_onLoad());
  }

  void _onChanged(VoidCallback change) {
    indicateNull();
    setState(() {
      touched = true;
      change();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: BigSlider(
                isHType: false,
                min: _min,
                max: _max,
                oldValue: currentValueL,
                newValue: newValueL,
                label: locale().controlNight,
                onChanged: (double value) {
                  _onChanged(() {
                    newValueL = value;
                    newValueH = value > newValueH ? value : newValueH;
                  });
                },
              ),
            ),
            Expanded(
              child: BigSlider(
                isHType: true,
                min: _min,
                max: _max,
                oldValue: currentValueH,
                newValue: newValueH,
                label: locale().controlDay,
                onChanged: (double value) {
                  _onChanged(() {
                    newValueH = value;
                    newValueL = value < newValueL ? value : newValueL;
                  });
                },
              ),
            ),
          ],
        ),
        OutlinedButton(onPressed: busy ? null : _onSave, child: Text(locale().save)),
        const SizedBox(height: 10.0),
        WeekSlider(times: weekly, onChanged: (List<List<bool>> times) => _onChanged(() => weekly = times)),
      ],
    );
  }
}
