import 'dart:async';
import 'dart:io';

import 'package:bavartec_stc/http.dart';
import 'package:bavartec_stc/secure.dart';
import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Why something did not work; i18n.dart has a text for each.
enum Problem {
  notFound,
  tooOld,
  unpaired,
  pairingClosed,
  pairingFailed,
  locked,
  untrusted,
  refused,
  unsupported,
  mqttMissing,
  mqttFailed,
  mqttLogin,
  mqttCertificate,
  mqttDevice,
}

class StcException implements Exception {
  const StcException(this.problem);

  final Problem problem;

  @override
  String toString() => 'StcException: ${problem.name}';
}

/// What an unpaired client may know about the controller.
class DeviceStatus {
  const DeviceStatus({required this.open, required this.paired});

  /// The pairing window is open: somebody held the button.
  final bool open;

  /// At least one phone is paired.
  final bool paired;
}

/// Finds the controller and talks STC2 to it (docs/PROTOCOL.md in the firmware repository).
class Device {
  /// Changed only by tests.
  static String hostname = 'smart-thermo-control';

  /// In the controller's own network. Changed only by tests.
  static String setupAddress = '192.168.4.1';

  static const String _addressKey = '/device/address';

  /// Set while the phone is in the controller's own network, and by tests.
  static String? fixedAddress;

  static String? _address;

  /// The address is not trusted: whoever answers there cannot read a call or
  /// forge a reply without the pairing key.
  static Future<String> _locate() async {
    final String? known = fixedAddress ?? _address;

    if (known != null) {
      return known;
    }

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? last = prefs.getString(_addressKey);

    // the router may have given it to another device since
    if (last != null && await _speaksStc2(last)) {
      return _address = last;
    }

    final String? found = await _browse();

    if (found != null) {
      await prefs.setString(_addressKey, found);
      return _address = found;
    }

    // some networks drop service discovery but still resolve names
    if (await _probe('$hostname.local') != null) {
      return _address = '$hostname.local';
    }

    throw const StcException(Problem.notFound);
  }

  static Future<HttpResult?> _probe(String address) {
    return Http.send('GET', 'http://$address/pair/status', timeout: const Duration(seconds: 2));
  }

  static Future<bool> _speaksStc2(String address) async => _parse((await _probe(address))?.body ?? '')['v'] == '2';

  /// Asks for the service over mDNS.
  static Future<String?> _browse() async {
    final BonsoirDiscovery discovery = BonsoirDiscovery(type: '_http._tcp', printLogs: false);
    final Completer<String?> result = Completer<String?>();
    StreamSubscription<BonsoirDiscoveryEvent>? events;

    try {
      await discovery.initialize();
      events = discovery.eventStream?.listen((BonsoirDiscoveryEvent event) {
        final BonsoirService? service = event.service;

        if (service == null || !service.name.startsWith(hostname)) {
          return;
        }

        if (event is BonsoirDiscoveryServiceFoundEvent) {
          discovery.serviceResolver.resolveService(service);
        } else if (event is BonsoirDiscoveryServiceResolvedEvent || event is BonsoirDiscoveryServiceUpdatedEvent) {
          for (final String address in service.hostAddresses) {
            if (InternetAddress.tryParse(address)?.type == InternetAddressType.IPv4 && !result.isCompleted) {
              result.complete('$address:${service.port}');
            }
          }
        }
      });
      await discovery.start();
      return await result.future.timeout(const Duration(seconds: 5), onTimeout: () => null);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    } finally {
      await events?.cancel();

      try {
        await discovery.stop();
      } on Exception {
        // it never started
      }
    }
  }

  static void forgetAddress() => _address = null;

  // The controller serves one connection at a time, so calls queue up here
  // instead of timing out there.
  static Future<void> _queue = Future<void>.value();

  static Future<T> _exclusive<T>(Future<T> Function() action) {
    final Future<T> result = _queue.then((void _) => action());
    _queue = result.then((T _) {}, onError: (Object _) {});
    return result;
  }

  /// One plain request. A known address that went silent is looked up again once,
  /// unless the request may have had an effect already.
  static Future<HttpResult> _plain(String method, String path, {String? body}) async {
    for (int attempt = 0; ; attempt++) {
      final HttpResult? result = await Http.send(method, 'http://${await _locate()}$path', body: body);

      if (result != null) {
        return result;
      }

      forgetAddress();

      if (method != 'GET' || attempt > 0 || fixedAddress != null) {
        throw const StcException(Problem.notFound);
      }
    }
  }

  static Future<DeviceStatus> status() => _exclusive(_status);

  static Future<DeviceStatus> _status() async {
    final HttpResult result = await _plain('GET', '/pair/status');
    final Map<String, String> reply = result.status == 200 ? _parse(result.body) : const {};

    if (reply['v'] != '2') {
      forgetAddress();
      throw const StcException(Problem.tooOld);
    }

    return DeviceStatus(open: reply['open'] == '1', paired: reply['paired'] == '1');
  }

  /// Works only while the pairing window is open.
  static Future<void> pair() {
    return _exclusive(() async {
      await _status();

      final PairingRequest request = await PairingRequest.create();
      final HttpResult result = await _plain('POST', '/pair/begin', body: 'pub=${toHex(request.publicKey)}');

      if (result.status != 200) {
        throw StcException(result.status == 403 ? Problem.pairingClosed : Problem.pairingFailed);
      }

      final Pairing? pairing = await request.finish(_parse(result.body));

      if (pairing == null) {
        throw const StcException(Problem.pairingFailed);
      }

      await Pairing.save(pairing);
    });
  }

  /// One encrypted call. Returns the text of the reply, or throws [StcException].
  static Future<String> call(String path, [Map<String, String?> form = const {}]) {
    return _exclusive(() async {
      final Pairing? pairing = await Pairing.load();

      if (pairing == null) {
        throw const StcException(Problem.unpaired);
      }

      int refused = 0;

      for (int attempt = 0; attempt < 12; attempt++) {
        final HttpResult nonceResult = await _plain('GET', '/auth/nonce');
        final List<int>? nonce = nonceResult.status == 200 ? fromHex(_parse(nonceResult.body)['n'], 16) : null;

        if (nonce == null) {
          throw StcException(nonceResult.status == 403 ? Problem.unpaired : Problem.tooOld);
        }

        final SealedCall call = await SealedCall.seal(pairing, nonce, path, Http.urlEncode(form));
        final HttpResult? result = await Http.send(
          'POST',
          'http://${await _locate()}$path',
          body: call.body,
          headers: {'authorization': call.authorization},
        );

        if (result == null) {
          forgetAddress();
          throw const StcException(Problem.notFound);
        }

        switch (result.status) {
          case 200:
            final (int, String)? reply = await call.open(result.body);
            return _text(reply);
          case 401 when refused++ == 0:
            continue; // the nonce expired on the way
          case 401 || 403:
            throw const StcException(Problem.unpaired);
          case 429 when result.body == 'busy':
            await Future<void>.delayed(const Duration(seconds: 1));
          case 429:
            throw const StcException(Problem.locked);
          default:
            throw const StcException(Problem.untrusted);
        }
      }

      throw const StcException(Problem.locked);
    });
  }

  static String _text((int, String)? reply) {
    return switch (reply) {
      null => throw const StcException(Problem.untrusted),
      (200 || 204, final String text) => text,
      (501, _) => throw const StcException(Problem.unsupported),
      _ => throw const StcException(Problem.refused),
    };
  }

  static Map<String, String> _parse(String text) => parseForm(text);
}

/// Like [Uri.splitQueryString], but broken input gives an empty map instead of an exception.
Map<String, String> parseForm(String text) {
  try {
    return Uri.splitQueryString(text);
  } on Exception {
    return const {};
  } on ArgumentError {
    return const {};
  }
}
