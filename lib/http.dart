import 'dart:async';
import 'dart:io';

import 'package:http/http.dart';
import 'package:http/io_client.dart';

class HttpResult {
  HttpResult(this.status, this.body);

  final int status;
  final String body;
}

class Http {
  // the controller hangs up after 2 s without a request; be earlier
  static final Client _client = IOClient(
    HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..idleTimeout = const Duration(seconds: 1),
  );

  /// application/x-www-form-urlencoded; entries without a value are left out.
  static String urlEncode(Map<String, String?> data) {
    return [
      for (final MapEntry<String, String?>(:String key, :String? value) in data.entries)
        if (value != null) '${Uri.encodeQueryComponent(key)}=${Uri.encodeQueryComponent(value)}',
    ].join('&');
  }

  /// Null if there was no answer at all.
  static Future<HttpResult?> send(
    String method,
    String url, {
    String? body,
    Map<String, String>? headers,
    Duration timeout = const Duration(seconds: 8),
    bool again = true,
  }) async {
    final Uri uri = Uri.parse(url);

    try {
      final Response response =
          await (method == 'GET'
                  ? _client.get(uri, headers: headers)
                  : _client.post(uri, body: body ?? '', headers: {'content-type': 'text/plain', ...?headers}))
              .timeout(timeout);
      return HttpResult(response.statusCode, response.body);
    } on TimeoutException {
      return null;
    } on ClientException {
      // A server may hang up on an idle connection just when it is used again.
      return method == 'GET' && again ? send(method, url, headers: headers, timeout: timeout, again: false) : null;
    } on IOException {
      return null;
    }
  }
}
