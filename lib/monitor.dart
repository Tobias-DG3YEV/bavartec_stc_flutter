import 'dart:async';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/mqtt.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Status light, in rising order of what wins when two of them are combined.
enum Light { blue, red, yellow, green }

/// Watches the connections to the controller and the broker while the app is in use.
class Monitor extends ChangeNotifier with WidgetsBindingObserver {
  Monitor._();

  static final Monitor instance = Monitor._();

  static const Duration _interval = Duration(seconds: 5);
  static const Duration _logInterval = Duration(minutes: 5);
  static const String _seenKey = '/log/seen';

  Light device = Light.yellow;
  Light mqtt = Light.yellow;

  /// The user's last action; blue if there is none to report.
  Light _action = Light.blue;

  /// Something the user should know, shown once by main.dart: a problem, or that
  /// there are new events.
  Problem? hint;
  bool newEvents = false;

  bool paused = false;

  /// During setup the phone is in the controller's network and the page is in charge.
  bool held = false;

  Timer? _timer;
  bool _busy = false;
  DateTime? _logRead;
  bool _ownChange = false;
  final Set<Problem> _hinted = {};

  Light get light {
    if (_action != Light.blue) {
      return _action;
    }

    return Light.values[device.index > mqtt.index ? device.index : mqtt.index];
  }

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _run();
  }

  void indicate(Light light) {
    _action = light;
    _notify();
  }

  /// This phone changed a setting: that is no news for its user.
  void ownChange() {
    _ownChange = true;
    _logRead = null;
  }

  // Pages report from initState() too, when nothing may be marked for rebuilding.
  void _notify() => scheduleMicrotask(notifyListeners);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // the systems cut connections in the background, without telling
      paused = true;
      _timer?.cancel();
      MQTT.disconnect();
    } else if (state == AppLifecycleState.resumed && paused) {
      paused = false;
      Device.forgetAddress(); // it may be another network by now
      _logRead = null;
      _run();
    }
  }

  void _run() {
    _timer?.cancel();
    _timer = Timer.periodic(_interval, (Timer _) => _check());
    unawaited(_check());
  }

  Future<void> _check() async {
    if (_busy || held || paused) {
      return;
    }

    _busy = true;

    try {
      mqtt = MQTT.maybeConnect() ? Light.green : Light.red;
      _notify();

      await Device.status();
      device = Light.green;

      final DateTime? read = _logRead;

      if (read == null || DateTime.now().difference(read) > _logInterval) {
        await Api.debugQuery(); // remote control needs the controller's MAC address
        await _readLog();
        _logRead = DateTime.now();
      }
    } on StcException catch (e) {
      device = e.problem == Problem.notFound || e.problem == Problem.tooOld ? Light.red : device;

      if ((e.problem == Problem.unpaired || e.problem == Problem.tooOld) && _hinted.add(e.problem)) {
        hint = e.problem;
      }
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> _readLog() async {
    final List<LogEntry> log = await Api.log();
    final int seen = await seenEvents() ?? 0;

    if (log.isEmpty) {
      return;
    }

    // after a factory reset the numbers start again
    final bool known = seen > 0 && log.first.number <= seen && log.any((LogEntry e) => e.number == seen);

    if (seen == 0 || _ownChange) {
      _ownChange = false;
      await markSeen(log);
    } else if (!known) {
      newEvents = true;
    }
  }

  static Future<int?> seenEvents() async => (await SharedPreferences.getInstance()).getInt(_seenKey);

  static Future<void> markSeen(List<LogEntry> log) async {
    if (log.isNotEmpty) {
      await (await SharedPreferences.getInstance()).setInt(_seenKey, log.first.number);
    }
  }
}
