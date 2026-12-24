import 'dart:async';
import 'dart:convert';

import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/http.dart';
import 'package:bavartec_stc/mqtt.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:bavartec_stc/tz.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One line of the controller's event log.
class LogEntry {
  LogEntry(this.number, this.time, this.event, this.detail);

  static const int setupOpened = 2;

  final int number;

  /// Null if the controller did not know the time.
  final DateTime? time;

  final int event;
  final int detail;

  /// "number,unixtime,event,detail;...", latest first
  static List<LogEntry> parse(String text) {
    final List<LogEntry> entries = [];

    for (final String line in text.split(';')) {
      final List<int?> values = line.split(',').map(int.tryParse).toList();

      if (values case [final int number, final int time, final int event, final int detail]) {
        entries.add(
          LogEntry(number, time == 0 ? null : DateTime.fromMillisecondsSinceEpoch(time * 1000), event, detail),
        );
      }
    }

    return entries;
  }
}

class WifiNetwork {
  WifiNetwork(this.ssid, this.signal, this.secured);

  final String ssid;
  final int signal; // dBm
  final bool secured;

  /// Null while the controller is still looking; otherwise the strongest first,
  /// every name once.
  static List<WifiNetwork>? parse(Map<String, String> reply) {
    final int? count = int.tryParse(reply['n'] ?? '');

    if (count == null) {
      return null;
    }

    final Map<String, WifiNetwork> networks = {};

    for (int i = 0; i < count; i++) {
      final WifiNetwork network = WifiNetwork(
        reply['s$i'] ?? '',
        int.tryParse(reply['r$i'] ?? '') ?? -100,
        reply['e$i'] != '0',
      );

      if (network.ssid.isNotEmpty && network.signal > (networks[network.ssid]?.signal ?? -1000)) {
        networks[network.ssid] = network;
      }
    }

    return networks.values.toList()..sort((WifiNetwork a, WifiNetwork b) => b.signal - a.signal);
  }
}

/// The calls of the controller, all of which throw [StcException].
class Api {
  static Future<Map<String, String>> _query(String path, [Map<String, String?> form = const {}]) async {
    return parseForm(await Device.call(path, form));
  }

  static Future<Map<String, String>> configInput(String type) => _query('/config/input', {'type': type});

  /// Null: forget the broker and the account.
  static Future<void> configMQTT(MQTT? config) {
    return Device.call('/config/mqtt', {
      if (config != null) ...{
        'server': config.server,
        'port': '${config.port}',
        'user': config.user,
        'pass': config.pass,
      },
    });
  }

  /// Returns the switch setting that the sensor needs.
  static Future<String> configSensor(String sensor) => Device.call('/config/sensor', {'sensor': sensor});

  static Future<void> configWifi(String ssid, String pass) {
    return Device.call('/config/wifi', {'ssid': ssid, 'pass': pass});
  }

  static Future<List<WifiNetwork>?> wifiScan() async => WifiNetwork.parse(await _query('/wifi/scan'));

  static Future<String> wifiStatus() async => (await _query('/wifi/status'))['state'] ?? '';

  /// Settings by name, as they go over the network and over MQTT. Temperatures in °C.
  static Map<String, String> controlForm({
    bool? enabled,
    double? controlValue,
    double? nightValue,
    List<String>? weekly,
  }) {
    String toKelvin(double celsius) => (celsius + kelvin).toStringAsFixed(2);

    return {
      if (enabled != null) 'enabled': '$enabled',
      if (controlValue != null) 'controlValue': toKelvin(controlValue),
      if (nightValue != null) 'nightValue': toKelvin(nightValue),
      if (weekly != null) 'weekly': weekly.join(),
    };
  }

  /// Sends the phone's time zone along: in reach of the controller it is the right one.
  static Future<void> control(Map<String, String> form) {
    return Device.call('/control', {...form, 'tz': posixTimeZone()});
  }

  static Future<Map<String, String>> debugListen() => _query('/debug/listen');

  static Future<Map<String, String>> debugQuery() async {
    final Map<String, String> reply = await _query('/debug/query');
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    for (final String key in const ['macSTA', 'version']) {
      if (reply[key] case final String value) {
        await prefs.setString('/debug/query/$key', value);
      }
    }

    return reply;
  }

  static Future<List<LogEntry>> log() async => LogEntry.parse(await Device.call('/log'));

  /// Removes this phone, or every phone, from the controller.
  static Future<void> forget({bool all = false}) async {
    await Device.call('/pair/forget', {if (all) 'all': '1'});
    await Pairing.save(null);
  }

  static Future<void> factoryReset() async {
    await Device.call('/factory-reset');
    await Pairing.save(null);
  }

  static Future<void> restart() => Device.call('/restart');

  static Future<void> update() => Device.call('/update');

  static Future<bool> submitFeedback(String message, String contactMethod) async {
    final HttpResult? result = await postJson('https://www.bavartec.de/php/feedback.php', {
      'message': message,
      'contactMethod': contactMethod,
    });
    return result != null && (result.status == 200 || result.status == 204);
  }

  static Future<HttpResult?> postJson(String url, Map<String, String> data) {
    return Http.send('POST', url, body: jsonEncode(data), headers: {'content-type': 'application/json'});
  }
}
