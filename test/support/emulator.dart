import 'dart:io';
import 'dart:math';

import 'package:bavartec_stc/http.dart';

/// The real firmware as a program for this computer: tools/emulator/build.sh in the
/// firmware repository. Its path is in the environment variable STC_EMULATOR.
class Emulator {
  Emulator._(this.directory, this._shift);

  static final String? binary = Platform.environment['STC_EMULATOR'];
  static const int speed = 4; // of the device's clock

  final Directory directory;
  final int _shift;
  Process? _process;

  String get address => '127.0.0.1:${_shift + 80}';

  /// [files] is an image of its file system, which holds the certificate authorities.
  static Future<Emulator> create({File? files}) async {
    final Directory directory = await Directory.systemTemp.createTemp('stc');
    final Emulator emulator = Emulator._(directory, 21000 + Random().nextInt(20000));
    File('${directory.path}/eeprom').writeAsBytesSync(List<int>.filled(4096, 0xff));
    emulator.set('networks', 'HomeNet\tsecret pass&1=%\t-50\nCafé\t-\t-70\n');
    Directory('${directory.path}/files').createSync();
    await files?.copy('${directory.path}/files/stc-spiffs64KB');
    await emulator.start();
    return emulator;
  }

  Future<void> start() async {
    // the emulated serial port must not be a pipe
    _process = await Process.start(
      'sh',
      ['-c', 'exec "$binary" -s $_shift -l -i lo -S 64 -L 0 -P "\$PWD/files" < /dev/null >> log 2>&1'],
      workingDirectory: directory.path,
      environment: {'STC_EMU_SPEED': '$speed'},
    );

    for (int i = 0; i < 200; i++) {
      if (await Http.send('GET', 'http://$address/pair/status') != null) {
        return;
      }

      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    throw StateError('the emulator does not start: ${get('log')}');
  }

  Future<void> stop() async {
    _process?.kill(ProcessSignal.sigkill);
    await _process?.exitCode;
  }

  /// The firmware ends the program when it restarts.
  Future<void> restarted() async {
    await _process!.exitCode.timeout(const Duration(seconds: 10));
    await start();
  }

  Future<void> dispose() async {
    await stop();
    await directory.delete(recursive: true);
  }

  void set(String name, Object value) {
    File('${directory.path}/$name.tmp')
      ..writeAsStringSync('$value')
      ..renameSync('${directory.path}/$name');
  }

  String get(String name) {
    final File file = File('${directory.path}/$name');
    return file.existsSync() ? file.readAsStringSync() : '';
  }

  /// Holds the button until the device opens pairing.
  Future<void> press() async {
    set('button', 1);
    await Future<void>.delayed(const Duration(milliseconds: 3300 ~/ speed));
    set('button', 0);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  /// Connects a sensor of [ohms] with the switches set for [reference] ohms.
  void sensor(double ohms, double reference) {
    final double parallel = 1 / (1 / ohms + 1 / 1e6); // pulldown of the board
    set('adc', (3.3 * parallel / (parallel + reference) * 1023).clamp(0, 1023).round());
  }
}
