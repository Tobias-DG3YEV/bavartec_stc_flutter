import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Just enough of an MQTT 3.1.1 broker for tests, with the topic rule of the real
/// one: an account reaches the topics below user/NAME/ and nothing else.
class Broker {
  Broker._(this._server);

  final ServerSocket _server;
  final List<_Session> _sessions = [];

  /// Every accepted message, as "topic=payload".
  final List<String> messages = [];

  int get port => _server.port;

  static Future<Broker> start(String user, String pass) async {
    final Broker broker = Broker._(await ServerSocket.bind(InternetAddress.loopbackIPv4, 0));
    broker._server.listen((Socket socket) => _Session(broker, socket, user, pass));
    return broker;
  }

  Future<void> stop() async {
    for (final _Session session in [..._sessions]) {
      session.socket.destroy();
    }

    await _server.close();
  }

  bool subscribed(String topic) => _sessions.any((_Session s) => s.matches(topic));

  void _publish(String topic, List<int> payload) {
    messages.add('$topic=${utf8.decode(payload)}');

    for (final _Session session in _sessions.where((_Session s) => s.matches(topic))) {
      session.send(0x30, [..._string(topic), ...payload]);
    }
  }

  static List<int> _string(String text) {
    final List<int> bytes = utf8.encode(text);
    return [bytes.length >> 8, bytes.length & 0xff, ...bytes];
  }
}

class _Session {
  _Session(this.broker, this.socket, this.user, this.pass) {
    socket.listen(
      _onData,
      onDone: () => broker._sessions.remove(this),
      onError: (Object _) => broker._sessions.remove(this),
    );
  }

  final Broker broker;
  final Socket socket;
  final String user;
  final String pass;
  final List<String> filters = [];
  List<int> _buffer = [];

  bool matches(String topic) {
    return filters.any((String f) => f == topic || f.endsWith('/#') && topic.startsWith(f.substring(0, f.length - 1)));
  }

  bool _allowed(String topic) => topic.startsWith('user/$user/');

  void send(int type, List<int> body) {
    final List<int> length = [];
    int rest = body.length;

    do {
      length.add(rest % 128 | (rest >= 128 ? 128 : 0));
      rest ~/= 128;
    } while (rest > 0);

    socket.add([type, ...length, ...body]);
  }

  void _onData(Uint8List data) {
    _buffer = [..._buffer, ...data];

    while (_buffer.length >= 2) {
      int length = 0;
      int at = 1;

      for (int shift = 0; ; shift += 7) {
        if (at >= _buffer.length) {
          return;
        }

        final int byte = _buffer[at++];
        length |= (byte & 127) << shift;

        if (byte < 128) {
          break;
        }
      }

      if (_buffer.length < at + length) {
        return;
      }

      final int type = _buffer[0];
      final List<int> body = _buffer.sublist(at, at + length);
      _buffer = _buffer.sublist(at + length);
      _handle(type, body);
    }
  }

  void _handle(int type, List<int> body) {
    int at = 0;

    String next() {
      final int length = body[at] << 8 | body[at + 1];
      final String text = utf8.decode(body.sublist(at + 2, at + 2 + length));
      at += 2 + length;
      return text;
    }

    switch (type >> 4) {
      case 1: // CONNECT: protocol, level, flags, keep alive, client id, [will], user, password
        next();
        final int flags = body[at + 1];
        at += 4;
        next();

        if (flags & 4 != 0) {
          next();
          next();
        }

        final bool good = flags & 0xc0 == 0xc0 && next() == user && next() == pass;
        send(0x20, [0, good ? 0 : 4]);

        if (good) {
          broker._sessions.add(this);
        } else {
          socket.destroy();
        }
      case 3: // PUBLISH
        final String topic = next();

        if (type & 6 != 0) {
          send(0x40, body.sublist(at, at + 2));
          at += 2;
        }

        if (_allowed(topic)) {
          broker._publish(topic, body.sublist(at));
        }
      case 8: // SUBSCRIBE
        final List<int> id = body.sublist(0, 2);
        final List<int> codes = [];
        at = 2;

        while (at < body.length) {
          final String filter = next();
          final bool allowed = _allowed(filter);
          codes.add(allowed ? body[at] : 0x80);
          at++;

          if (allowed) {
            filters.add(filter);
          }
        }

        send(0x90, [...id, ...codes]);
      case 12:
        send(0xd0, const []);
    }
  }
}
