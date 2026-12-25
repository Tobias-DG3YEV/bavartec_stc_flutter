import 'dart:convert';
import 'dart:io';

import 'package:bavartec_stc/http.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers the first request of every connection and hangs up at the second one,
/// like the controller when its 2 s are over at that moment.
Future<ServerSocket> _impatient(List<String> requests) async {
  final ServerSocket server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);

  server.listen((Socket socket) {
    bool answered = false;
    socket.listen((List<int> data) {
      requests.add(utf8.decode(data).split(' ').first);

      if (answered) {
        socket.destroy();
      } else {
        socket.write('HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: keep-alive\r\n\r\nok');
      }

      answered = true;
    }, onError: (Object _) {});
  });
  addTearDown(server.close);
  return server;
}

void main() {
  test('a read survives that the box hangs up on the idle connection', () async {
    final List<String> requests = [];
    final String url = 'http://127.0.0.1:${(await _impatient(requests)).port}/';

    expect((await Http.send('GET', url))?.body, 'ok');
    expect((await Http.send('GET', url))?.body, 'ok');
    expect(requests, ['GET', 'GET', 'GET']);
  });

  test('a call that may have had an effect is not repeated', () async {
    final List<String> requests = [];
    final String url = 'http://127.0.0.1:${(await _impatient(requests)).port}/';

    expect((await Http.send('GET', url))?.body, 'ok');
    expect(await Http.send('POST', url), isNull);
    expect(requests, ['GET', 'POST']);
  });

  test('an idle connection is given up before the box does it', () async {
    final List<String> requests = [];
    final String url = 'http://127.0.0.1:${(await _impatient(requests)).port}/';

    expect((await Http.send('GET', url))?.body, 'ok');
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    expect((await Http.send('POST', url))?.body, 'ok');
  });
}
