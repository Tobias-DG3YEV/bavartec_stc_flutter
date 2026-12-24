import 'dart:math';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/dip.dart';
import 'package:bavartec_stc/i18n.dart';
import 'package:bavartec_stc/mqtt.dart';
import 'package:bavartec_stc/tz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Clock changes twice a year, on the [nth] (5 = last) [weekday] at [hour] local standard time.
OffsetAt zone(int standard, int summer, (int, int, int, int) start, (int, int, int, int) end) {
  DateTime change(int year, (int, int, int, int) rule, int offset) {
    final (int month, int nth, int weekday, int minutes) = rule;
    final List<DateTime> days = [
      for (int d = 1; d <= 31; d++)
        if (DateTime.utc(year, month, d) case final DateTime day when day.month == month && day.weekday == weekday) day,
    ];
    return (nth == 5 ? days.last : days[nth - 1]).add(Duration(minutes: minutes - offset));
  }

  return (DateTime utc) {
    final DateTime begins = change(utc.year, start, standard);
    final DateTime ends = change(utc.year, end, summer);
    final bool isSummer = begins.isBefore(ends)
        ? !utc.isBefore(begins) && utc.isBefore(ends)
        : !utc.isBefore(begins) || utc.isBefore(ends);
    return Duration(minutes: isSummer ? summer : standard);
  };
}

/// What the C library of the device makes of a rule in whole hours.
OffsetAt evaluate(String posix) {
  final List<int> n = [for (final Match m in RegExp(r'-?\d+').allMatches(posix)) int.parse(m[0]!)];
  (int, int, int, int) rule(int i) => (n[i], n[i + 1], n[i + 2] == 0 ? 7 : n[i + 2], n[i + 3] * 60);
  return zone(-n[0] * 60, -n[1] * 60, rule(2), rule(6));
}

Iterable<String> paths(dynamic tree, [String prefix = '']) sync* {
  if (tree is Map) {
    for (final MapEntry<dynamic, dynamic> entry in tree.entries) {
      yield* paths(entry.value, '$prefix/${entry.key}');
    }
  } else {
    yield '$prefix ${tree is List ? tree.length : ''}';
  }
}

void main() {
  group('time zone', () {
    for (int year = 2024; year < 2036; year++) {
      test('rules in $year', () {
        expect(
          posixTimeZone(offsetAt: zone(60, 120, (3, 5, 7, 120), (10, 5, 7, 180)), year: year),
          'STD-1DST-2,M3.5.0/2,M10.5.0/3',
          reason: 'Berlin',
        );
        expect(
          posixTimeZone(offsetAt: zone(0, 60, (3, 5, 7, 60), (10, 5, 7, 120)), year: year),
          'STD0DST-1,M3.5.0/1,M10.5.0/2',
          reason: 'London',
        );
        expect(
          posixTimeZone(offsetAt: zone(-300, -240, (3, 2, 7, 120), (11, 1, 7, 120)), year: year),
          'STD5DST4,M3.2.0/2,M11.1.0/2',
          reason: 'New York',
        );
        expect(
          posixTimeZone(offsetAt: zone(630, 660, (10, 1, 7, 120), (4, 1, 7, 120)), year: year),
          'STD-10:30DST-11,M10.1.0/2,M4.1.0/2',
          reason: 'Lord Howe',
        );
        expect(
          posixTimeZone(offsetAt: zone(765, 825, (9, 5, 7, 165), (4, 1, 7, 225)), year: year),
          'STD-12:45DST-13:45,M9.5.0/2:45,M4.1.0/3:45',
          reason: 'Chatham',
        );

        // Cairo, "last Thursday 24:00": there is more than one way to write it
        final OffsetAt cairo = zone(120, 180, (4, 5, 5, 0), (10, 5, 4, 24 * 60));
        final OffsetAt rule = evaluate(posixTimeZone(offsetAt: cairo, year: year));

        for (DateTime t = DateTime.utc(year); t.year < year + 5; t = t.add(const Duration(hours: 1))) {
          expect(rule(t), cairo(t), reason: '$t');
        }
      });
    }

    test('without daylight saving time', () {
      expect(posixTimeZone(offsetAt: (DateTime _) => const Duration(hours: 5, minutes: 30)), 'STD-5:30');
      expect(posixTimeZone(offsetAt: (DateTime _) => Duration.zero), 'STD0');
      expect(posixTimeZone(offsetAt: (DateTime _) => const Duration(hours: -3, minutes: -30)), 'STD3:30');
    });

    test('fits into the 47 characters of the device', () {
      expect('STD-12:45DST-13:45,M9.5.0/2:45,M10.5.0/23:45'.length, lessThan(48));
    });

    test('of this computer', () => expect(posixTimeZone(), matches(r'^STD-?\d')));
  });

  group('MQTT account', () {
    final MyLocalizations en = MyLocalizations(const Locale('en'));
    String? check(String server, int? port, [String user = 'user', String pass = 'secret']) {
      return MQTT(server: server, port: port, user: user, pass: pass).validate(en);
    }

    test('servers', () {
      for (final String server in [
        'mqtt.example.org',
        'a.b-c.example',
        'MQTT.Example.ORG',
        '192.168.1.20',
        'pi.local',
      ]) {
        expect(check(server, 8883), isNull, reason: server);
      }

      for (final String server in [
        '',
        'broker',
        'mqtt..org',
        '-a.org',
        'a b.org',
        'mqttXorg',
        '1.2.3',
        '1.2.3.256',
        '1.2.3.4.5',
        'x.org/y',
        'evil@x.org',
      ]) {
        expect(check(server, 8883), en.validateServer, reason: server);
      }
    });

    test('ports', () {
      for (final int? port in [null, 0, -1, 65536]) {
        expect(check('mqtt.example.org', port), en.validatePort);
      }
    });

    test('unencrypted only in the own network', () {
      expect(check('mqtt.example.org', 1883), en.validateInsecure);
      expect(check('8.8.8.8', 1883), en.validateInsecure);
      expect(check('172.32.0.1', 1883), en.validateInsecure);
      expect(check('10.example.org', 1883), en.validateInsecure);

      for (final String server in ['10.0.0.1', '172.16.0.1', '192.168.0.1', 'pi.local']) {
        expect(check(server, 1883), isNull, reason: server);
      }
    });

    test('users cannot reach the topics of others', () {
      for (final String user in ['', 'a/b', '+', '#', 'me/device/#']) {
        expect(check('mqtt.example.org', 8883, user), en.validateUser, reason: user);
      }
    });
  });

  test('settings go out in Kelvin', () {
    expect(Api.controlForm(enabled: true, controlValue: 21.5, nightValue: 18, weekly: ['01', '10']), {
      'enabled': 'true',
      'controlValue': '294.65',
      'nightValue': '291.15',
      'weekly': '0110',
    });
    expect(Api.controlForm(), isEmpty);
  });

  test('event log', () {
    final List<LogEntry> log = LogEntry.parse('12,1790000000,3,1;11,0,2,1;broken;');
    expect(log.map((LogEntry e) => (e.number, e.event, e.detail)), [(12, 3, 1), (11, 2, 1)]);
    expect(log[0].time!.toUtc().year, 2026);
    expect(log[1].time, isNull);
    expect(LogEntry.parse(''), isEmpty);
  });

  test('scan results: strongest first, every name once, no hidden ones', () {
    expect(WifiNetwork.parse(const {'state': 'scanning'}), isNull);
    final List<WifiNetwork> found = WifiNetwork.parse(const {
      'n': '4',
      's0': 'A', 'r0': '-80', 'e0': '1', //
      's1': 'B', 'r1': '-60', 'e1': '0',
      's2': 'A', 'r2': '-50', 'e2': '1',
      's3': '', 'r3': '-10', 'e3': '1',
    })!;
    expect(found.map((WifiNetwork n) => (n.ssid, n.signal, n.secured)), [('A', -50, true), ('B', -60, false)]);
  });

  group('translations', () {
    test('are complete', () {
      expect(paths(localizedValues['de']).toSet(), paths(localizedValues['en']).toSet());
    });

    test('exist for every problem and every event', () {
      for (final Locale locale in supportedLocales) {
        final MyLocalizations l = MyLocalizations(locale);
        Problem.values.map(l.problem).forEach((String text) => expect(text, isNotEmpty));
        expect(l.securityEvents, hasLength(10));
        expect(l.weekdays, hasLength(7));
      }
    });
  });

  // The model of tools/dip_sim.py: a user who sets the switches as shown, after a while.
  test('switch detection ends at the right setting', () {
    final Random random = Random(1);
    const double window = 0.99 / (3.3 - 0.99);

    for (int run = 0; run < 3000; run++) {
      final double sensor = 80 * pow(10, random.nextDouble() * 3.2).toDouble(); // 80 ohms to 127 kilohms
      final DipTracker tracker = DipTracker();
      String physical = tracker.assumed;
      DipState state = DipState.start;
      int polls = 0;

      while (state != DipState.done && ++polls < 200) {
        final double noise = (random.nextDouble() - 0.5) * 0.004;
        final double volts = (3.3 * sensor / (sensor + dipReference[physical]!) * (1 + noise) + noise / 2).clamp(
          0.0005,
          1.0,
        );
        final double r = dipReference[tracker.assumed]! * volts / (3.3 - volts);
        final int i = dipTypes.indexOf(tracker.assumed);
        final String recommended = i > 0 && r <= dipReference[dipTypes[i - 1]]! * window
            ? dipTypes[i - 1]
            : i < dipTypes.length - 1 && r > dipReference[tracker.assumed]! * window
            ? dipTypes[i + 1]
            : tracker.assumed;
        final bool moved = physical != tracker.assumed && random.nextInt(4) == 0;

        state = tracker.feed(r, recommended, confirmed: polls == 1 || (physical == tracker.assumed && polls % 7 == 0));

        if (moved || (physical != tracker.assumed && random.nextInt(4) == 0)) {
          physical = tracker.assumed;
        }
      }

      expect(state, DipState.done, reason: '$sensor ohms');
      expect(tracker.result! / sensor, closeTo(1, 0.1), reason: '$sensor ohms with ${tracker.assumed}');
    }
  });
}
