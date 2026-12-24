/// The phone's time zone as a POSIX TZ string, e.g. "STD-1DST,M3.5.0/2,M10.5.0/3"
/// for Central Europe. The controller needs it to run the schedule in local time.
///
/// The platforms only reveal a zone's name, which the controller cannot look up,
/// so the rule is derived from the offsets around the changes of the next years.
library;

typedef OffsetAt = Duration Function(DateTime utc);

class _Change {
  _Change(this.before, this.after, this.wall);

  final Duration before;
  final Duration after;

  /// What the clocks show at that moment, before they are changed.
  final DateTime wall;
}

String posixTimeZone({OffsetAt? offsetAt, int? year}) {
  final OffsetAt offset = offsetAt ?? (DateTime utc) => utc.toLocal().timeZoneOffset;
  final int start = year ?? DateTime.now().year;

  final List<List<_Change>> years = [for (int y = start; y < start + 5; y++) _changes(offset, y)];
  final List<_Change> now = years.first;

  if (now.length != 2 || now[0].before != now[1].after || now[0].after != now[1].before) {
    // no daylight saving time, or nothing that the format could express
    return 'STD${_offset(offset(DateTime.now().toUtc()))}';
  }

  final int toSummer = now[0].after > now[0].before ? 0 : 1;
  final String startRule = _rule(years, toSummer);
  final String endRule = _rule(years, 1 - toSummer);
  return 'STD${_offset(now[toSummer].before)}DST${_offset(now[toSummer].after)},$startRule,$endRule';
}

List<_Change> _changes(OffsetAt offset, int year) {
  final List<_Change> changes = [];
  DateTime day = DateTime.utc(year);

  while (day.year == year) {
    final DateTime next = day.add(const Duration(days: 1));

    if (offset(day) != offset(next)) {
      DateTime low = day;
      DateTime high = next;

      while (high.difference(low) > const Duration(minutes: 1)) {
        final DateTime middle = low.add(Duration(minutes: high.difference(low).inMinutes ~/ 2));

        if (offset(middle) == offset(day)) {
          low = middle;
        } else {
          high = middle;
        }
      }

      changes.add(_Change(offset(day), offset(next), high.add(offset(day))));
    }

    day = next;
  }

  return changes;
}

/// "Mm.w.d/h:mm": weekday d (0 = Sunday) of week w (5 = the last one) of month m.
String _rule(List<List<_Change>> years, int index) {
  final DateTime first = years.first[index].wall;

  // midnight can also be written as 24:00 of the day before
  for (final int shift in first.hour == 0 ? const [0, 1] : const [0]) {
    final DateTime day = first.subtract(Duration(days: shift));
    final int week = (day.day - 1) ~/ 7 + 1;

    // the fourth weekday of a month may also be the last: the other years decide
    for (final int w in _isLast(day) ? [5, week] : [week]) {
      final bool holds = years.every((List<_Change> changes) {
        if (changes.length != 2) {
          return false;
        }

        final DateTime wall = changes[index].wall;
        final DateTime other = wall.subtract(Duration(days: shift));
        return other.month == day.month &&
            other.weekday == day.weekday &&
            wall.hour == first.hour &&
            wall.minute == first.minute &&
            (w == 5 ? _isLast(other) : (other.day - 1) ~/ 7 + 1 == w);
      });

      if (holds) {
        return _format(day, w, first.hour + 24 * shift, first.minute);
      }
    }
  }

  // irregular: right for this year, and the app sends it again with every change
  return _format(first, _isLast(first) ? 5 : (first.day - 1) ~/ 7 + 1, first.hour, first.minute);
}

bool _isLast(DateTime day) => day.add(const Duration(days: 7)).month != day.month;

String _format(DateTime day, int week, int hour, int minute) {
  final String minutes = minute == 0 ? '' : ':${minute.toString().padLeft(2, '0')}';
  return 'M${day.month}.$week.${day.weekday % 7}/$hour$minutes';
}

/// POSIX counts offsets westwards.
String _offset(Duration offset) {
  final int minutes = offset.inMinutes.abs();
  final String rest = minutes % 60 == 0 ? '' : ':${(minutes % 60).toString().padLeft(2, '0')}';
  return '${offset.inMinutes > 0 ? '-' : ''}${minutes ~/ 60}$rest';
}
