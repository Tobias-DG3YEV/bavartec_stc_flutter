import 'dart:async';

import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/http.dart';
import 'package:bavartec_stc/mqtt.dart';
import 'package:bavartec_stc/platform.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:bavartec_stc/wifi.dart';

const String discovery_service = '_googlecast._tcp';

class Api {
  static Future<bool> earlyAbort() async {
    final WiFi config = await WiFi.load();

    if (config == null) {
      return true;
    }

    final List<String> connectivity = await WiFi.getConnectivity();

    if (connectivity == null) {
      return false;
    }

    final String wifiName = connectivity[0];
    return wifiName != config.ssid;
  }

  static Future<String> mdnsQuery({
    final bool idle = false,
  }) async {
    if (idle && await earlyAbort()) {
      return null;
    }

    return await Platform.discoverWifi();
  }

  /// Set when the device answered 401/403: the app has no (valid) pairing key.
  static bool pairingRequired = false;

  static Future<String> _request(
    final bool isPost,
    final String path,
    final Map<String, String> data, {
    final Map<String, String> secrets,
  }) async {
    final String service = await mdnsQuery();

    if (service == null) {
      return null;
    }

    final StcAuth auth = await StcAuth.load();

    if (auth == null) {
      pairingRequired = true;
      return null;
    }

    // a nonce is single-use and short-lived: one retry covers a lost race or a slow link
    for (int attempt = 0; attempt < 2; attempt++) {
      final HttpResult nonceResult = await Http.send('GET', service + '/auth/nonce');

      if (nonceResult == null || nonceResult.status != 200) {
        pairingRequired = nonceResult != null && nonceResult.status == 403;
        return null;
      }

      final String nonce = Uri.splitQueryString(nonceResult.body)['n'];

      if (nonce == null) {
        return null;
      }

      final Map<String, String> fields = Map<String, String>.from(data ?? <String, String>{});
      secrets?.forEach((final String name, final String value) {
        fields[name] = auth.encryptField(nonce, name, value ?? '');
      });

      final String method = isPost ? 'POST' : 'GET';
      final String body = isPost ? Http.urlEncode(fields) : '';
      final HttpResult result = await Http.send(
        method,
        service + path,
        body: body,
        headers: {
          'authorization': auth.authorization(nonce, method, path, body),
          'content-type': 'text/plain',
        },
      );

      if (result == null) {
        return null;
      }

      if (result.status == 401 && attempt == 0) {
        continue;
      }

      pairingRequired = result.status == 401 || result.status == 403;

      switch (result.status) {
        case 200:
          return result.body;
        case 204:
          return '';
        default:
          return null;
      }
    }

    return null;
  }

  /// Is the device currently accepting a new pairing (button long-pressed)?
  /// Returns null if the device cannot be reached.
  static Future<bool> pairingWindowOpen() async {
    final String service = await mdnsQuery();

    if (service == null) {
      return null;
    }

    final HttpResult result = await Http.send('GET', service + '/pair/status');

    if (result == null || result.status != 200) {
      return null;
    }

    return Uri.splitQueryString(result.body)['open'] == '1';
  }

  /// Pairs with the device. Works only while its pairing window is open (long
  /// press on the device button). The key is stored in the platform keystore.
  static Future<bool> pair() async {
    final String service = await mdnsQuery();

    if (service == null) {
      return false;
    }

    final HttpResult result = await Http.send('POST', service + '/pair/begin', body: '');

    if (result == null || result.status != 200) {
      return false;
    }

    final String key = Uri.splitQueryString(result.body)['key'];

    if (key == null || !StcAuth.isValidKeyHex(key)) {
      return false;
    }

    await SecureStore.write(SecureStore.pairingKey, key);
    pairingRequired = false;
    return true;
  }

  static Future<void> forgetPairing() async {
    await SecureStore.write(SecureStore.pairingKey, null);
    pairingRequired = true;
  }

  static Future<String> configInput(final String type) async {
    print("configInput <- $type");
    final String result = await _request(true, '/config/input', {
      'type': type?.toString(),
    });
    print("configInput -> $result");
    return result;
  }

  static Future<bool> configMQTT(final MQTT config) async {
    // never log the password
    print("configMQTT <- ${config?.server} | ${config?.port} | ${config?.user}");
    final String result = await _request(
      true,
      '/config/mqtt',
      {
        'server': config?.server,
        'port': config?.port?.toString(),
        'user': config?.user,
      },
      secrets: config == null ? null : {'pass': config.pass},
    );
    final bool success = result != null;
    print("configMQTT -> $success");
    return success;
  }

  static Future<String> configSensor(final String sensor) async {
    print("configSensor <- $sensor");
    final String result = await _request(true, '/config/sensor', {
      'sensor': sensor,
    });
    print("configSensor -> $result");
    return result;
  }

  static Future<bool> control(
      {final bool enabled,
      final double noControlValue,
      final double controlValue,
      final List<String> weekly,
      final List<String> nightly,
      final double nightValue}) async {
    print("control <- $enabled | $noControlValue | $controlValue | $weekly | $nightly | $nightValue");
    final String result = await _request(true, '/control', {
      'enabled': enabled?.toString(),
      'noControlValue': noControlValue == null ? null : (noControlValue + KELVIN).toString(),
      'controlValue': controlValue == null ? null : (controlValue + KELVIN).toString(),
      'weekly': weekly?.join(),
      'nightly': nightly?.join(),
      'nightValue': nightValue == null ? null : (nightValue + KELVIN).toString(),
    });
    final bool success = result != null;
    print("control -> $success");
    return success;
  }

  static Future<Map<String, String>> debugListen() async {
    print("listen");
    final String result = await _request(false, '/debug/listen', null);
    final bool success = result != null;
    print("listen -> $result");
    return success ? Uri.splitQueryString(result) : null;
  }

  static Future<Map<String, String>> debugQuery() async {
    print("query");
    final String result = await _request(false, '/debug/query', null);
    final bool success = result != null;
    print("query -> $result");
    return success ? Uri.splitQueryString(result) : null;
  }

  static Future<bool> restart() async {
    print("restart");
    final String result = await _request(true, '/restart', null);
    final bool success = result != null;
    print("restart -> $success");
    return success;
  }

  static Future<bool> update() async {
    print("update");
    final String result = await _request(true, '/update', null);
    final bool success = result != null;
    print("update -> $success");
    return success;
  }

  static Future<bool> submitFeedback(final String message, final String contactMethod) async {
    print("submitFeedback <- ${message?.length} characters");
    final String result = await Http.requestPostJson('https://www.bavartec.de/php/feedback.php', {
      'message': message,
      'contactMethod': contactMethod,
    });
    final bool success = result != null;
    print("submitFeedback -> $success");
    return success;
  }
}
