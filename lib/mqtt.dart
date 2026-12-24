import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/http.dart';
import 'package:bavartec_stc/i18n.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Account at a broker, and the connection to it, for control from anywhere.
class MQTT {
  MQTT({this.server = '', this.port, this.user = '', this.pass = ''});

  static const String defaultServer = 'mqtt.bavartec.de';
  static const int defaultPort = 8883;

  String server;
  int? port;
  String user;
  String pass;

  static MqttServerClient? _client;
  static Future<bool>? _connecting;

  static DateTime _nextTry = DateTime.fromMillisecondsSinceEpoch(0);
  static int _failures = 0;

  static Future<MQTT?> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? server = prefs.getString('/config/mqtt/server');

    if (server == null) {
      return null;
    }

    return MQTT(
      server: server,
      port: prefs.getInt('/config/mqtt/port'),
      user: prefs.getString('/config/mqtt/user') ?? '',
      pass: await SecureStore.read('/config/mqtt/pass') ?? '',
    );
  }

  static Future<void> save(MQTT? config) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    if (config == null) {
      await prefs.remove('/config/mqtt/server');
      await prefs.remove('/config/mqtt/port');
      await prefs.remove('/config/mqtt/user');
    } else {
      await prefs.setString('/config/mqtt/server', config.server);
      await prefs.setInt('/config/mqtt/port', config.port ?? defaultPort);
      await prefs.setString('/config/mqtt/user', config.user);
    }

    await SecureStore.write('/config/mqtt/pass', config?.pass);
    disconnect();
  }

  /// Text of the first mistake, or null.
  String? validate(MyLocalizations locale) {
    final int? port = this.port;

    if (!Regex.server.hasMatch(server)) {
      return locale.validateServer;
    }

    if (port == null || port < 1 || port > 65535) {
      return locale.validatePort;
    }

    if (!_transportAllowed(port)) {
      return locale.validateInsecure;
    }

    // these separate and select topics: with them an account could reach others'
    if (user.isEmpty || user.contains(RegExp('[/+#]'))) {
      return locale.validateUser;
    }

    if (server == defaultServer && pass.isEmpty) {
      return locale.validatePass;
    }

    return null;
  }

  static bool _secure(int port) => port == 8883 || port == 443;

  /// Credentials are only sent over TLS, except to a broker on the local network.
  /// Same rule as the firmware (stc_policy.h), which refuses anything else.
  bool _transportAllowed(int port) {
    if (_secure(port) || server.toLowerCase().endsWith('.local')) {
      return true;
    }

    final List<int> ip = InternetAddress.tryParse(server)?.rawAddress ?? const [];

    return ip.length == 4 &&
        (ip[0] == 10 || ip[0] == 127 || (ip[0] == 172 && ip[1] >= 16 && ip[1] <= 31) || (ip[0] == 192 && ip[1] == 168));
  }

  static bool connected() => _client?.connectionStatus?.state == MqttConnectionState.connected;

  /// For the status light: reconnects now and then, less often after failures.
  static bool maybeConnect() {
    if (!connected() && !DateTime.now().isBefore(_nextTry)) {
      unawaited(connect());
    }

    return connected();
  }

  static Future<bool> connect() {
    if (connected()) {
      return Future<bool>.value(true);
    }

    return _connecting ??= _connect().whenComplete(() => _connecting = null);
  }

  static Future<bool> _connect() async {
    final MQTT? config = await load();

    if (config == null) {
      return false;
    }

    final int port = config.port ?? defaultPort;
    final MqttServerClient client = MqttServerClient.withPort(config.server, await _clientId(), port)
      ..secure = _secure(port)
      ..keepAlivePeriod = 60
      ..connectTimeoutPeriod = 8000
      ..logging(on: false)
      ..setProtocolV311();

    client.onDisconnected = () {
      if (_client == client) {
        _client = null;
      }
    };

    try {
      await client.connect(config.user, config.pass);
    } on Exception {
      client.disconnect();
    }

    if (client.connectionStatus?.state != MqttConnectionState.connected) {
      final int wait = 1000 << min(_failures++, 6);
      _nextTry = DateTime.now().add(Duration(milliseconds: wait + Random().nextInt(wait)));
      return false;
    }

    _client = client;
    _failures = 0;
    return true;
  }

  static void disconnect() {
    _client?.disconnect();
    _client = null;
    _failures = 0;
    _nextTry = DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// Random and only known here: the broker needs to tell connections apart, not people.
  static Future<String> _clientId() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    String? id = prefs.getString('/mqtt/client');

    if (id == null) {
      id = 'stc${toHex(randomBytes(10))}';
      await prefs.setString('/mqtt/client', id);
    }

    return id;
  }

  /// Publishes settings and waits until the broker has all of them.
  static Future<void> publish(Map<String, String> settings) async {
    final MQTT? config = await load();

    if (config == null) {
      throw const StcException(Problem.mqttMissing);
    }

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? device = prefs.getString('/debug/query/macSTA');

    if (device == null) {
      throw const StcException(Problem.mqttDevice);
    }

    final MqttServerClient? client = await connect() ? _client : null;

    if (client == null) {
      throw const StcException(Problem.mqttFailed);
    }

    final Set<int> pending = {};
    final Set<int> done = {};
    final Completer<void> complete = Completer<void>();

    void check() {
      if (pending.length == settings.length && done.containsAll(pending) && !complete.isCompleted) {
        complete.complete();
      }
    }

    final StreamSubscription<MqttPublishMessage>? acknowledged = client.published?.listen((MqttPublishMessage m) {
      done.add(m.variableHeader?.messageIdentifier ?? -1);
      check();
    });

    try {
      for (final MapEntry<String, String>(:String key, :String value) in settings.entries) {
        final MqttClientPayloadBuilder builder = MqttClientPayloadBuilder()..addString(value);
        pending.add(
          client.publishMessage('user/${config.user}/device/$device/$key', MqttQos.atLeastOnce, builder.payload!),
        );
      }

      check();
      await complete.future.timeout(const Duration(seconds: 8));
    } on Exception {
      throw const StcException(Problem.mqttFailed);
    } finally {
      await acknowledged?.cancel();
    }
  }

  Future<String> register() => _account('register');

  Future<String> unregister() => _account('unregister');

  /// The server's answer is one of the keys under 'api' in i18n.dart.
  Future<String> _account(String action) async {
    final HttpResult? result = await Api.postJson('https://api.mqtt.bavartec.de/$action', {'user': user, 'pass': pass});
    return result != null && result.status == 200 ? result.body.trim() : 'no-response';
  }
}
