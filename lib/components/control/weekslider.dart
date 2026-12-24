import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/i18n.dart';
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';

const List<String> weeklyDefault = [
  '000000111000000001111100',
  '000000111000000001111100',
  '000000111000000001111100',
  '000000111000000001111100',
  '000000111000000001111100',
  '000000001111111111111100',
  '000000001111111111111100',
];

List<List<bool>> parseWeekly(List<String> text) {
  return text.map((line) => line.split('').map((c) => c == '1').toList(growable: false)).toList(growable: false);
}

List<String> printWeekly(List<List<bool>> times) {
  return times.map((day) => day.map((v) => v ? '1' : '0').join()).toList(growable: false);
}

/// Heating hours of the week: one line per day, drawn with the finger.
class WeekSlider extends StatefulWidget {
  const WeekSlider({super.key, required this.times, required this.onChanged});

  final List<List<bool>> times;

  final ValueChanged<List<List<bool>>> onChanged;

  @override
  State<WeekSlider> createState() => _WeekSliderState();
}

class _WeekSliderState extends MyState<WeekSlider> {
  late List<List<bool>> times = widget.times;

  int day = 0; // the one that the finger started on

  bool _hit(Offset global) {
    final Offset pointer = _pointer(global);
    final int y = pointer.dy.round();
    return pointer.dx >= 0.0 && pointer.dx < 24.0 && y >= 1 && y <= 14;
  }

  /// In hours, and in half lines.
  Offset _pointer(Offset global) {
    final Offset pointer = toLocal(global);
    final double width = context.size!.width;
    final double hour = (pointer.dx * width - WeekSliderPainter.margin) / WeekSliderPainter.innerWidth(width) * 24.0;
    return Offset(hour, pointer.dy * 14.0);
  }

  void _onDrag(Offset global, bool start) {
    final Offset pointer = _pointer(global);
    final int y = pointer.dy.round();

    if (start) {
      day = (y - 1) ~/ 2;
    }

    final int hour = pointer.dx.floor().clamp(0, 23);
    final bool on = y <= day * 2 + 1;

    setState(() {
      times = [...times];
      times[day] = [...times[day]]..[hour] = on;
    });
  }

  @override
  void didUpdateWidget(WeekSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    times = widget.times;
  }

  @override
  Widget build(BuildContext context) {
    return DragArea(
      hit: _hit,
      onDrag: _onDrag,
      onEnd: () => widget.onChanged(times),
      child: CustomPaint(
        size: const Size(double.infinity, 330.0),
        painter: WeekSliderPainter(times: times, locale: locale(), font: DefaultTextStyle.of(context).style),
      ),
    );
  }
}

class WeekSliderPainter extends CustomPainter {
  WeekSliderPainter({required this.times, required this.locale, required this.font});

  /// Left and right of the hours; the letters stand on the left.
  static const double margin = 15.0;

  static double innerWidth(double width) => width - 2 * margin - 2.0;

  final List<List<bool>> times;

  final MyLocalizations locale;

  final TextStyle font;

  static Paint _line(double width) {
    return Paint()
      ..color = Colors.black
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
  }

  TextPainter _text(String text, Color color, double size) {
    return TextPainter(
      text: TextSpan(
        style: font.copyWith(color: color, fontSize: size, height: 1.0),
        text: text,
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Paint raster = _line(0.15);
    final Paint quarter = _line(0.65);
    final Paint stroke = _line(1.5);

    final double width = innerWidth(size.width);
    final double line = size.height / 14;

    double x(int hour) => margin + width * hour / 24;

    for (int v = 1; v <= 14; v++) {
      canvas.drawLine(Offset(x(0), line * v), Offset(x(24), line * v), raster);
    }

    for (int d = 0; d < 7; d++) {
      final double high = line * (d * 2 + 1);
      final double low = line * (d * 2 + 2);

      for (int h = 0; h <= 24; h++) {
        canvas.drawLine(Offset(x(h), high), Offset(x(h), low), h % 6 == 0 ? quarter : raster);
      }

      final double middle = line * (d * 2 + 0.5);
      final TextPainter day = _text(locale.weekdays[d], Colors.black, 0.05 * size.height);
      day.paint(canvas, Offset(margin, middle - day.height / 2));

      if (d == 0) {
        for (int h = 6; h <= 24; h += 6) {
          final TextPainter label = _text('${h.toString().padLeft(2, '0')}:00', Colors.black, 0.05 * size.height);
          label.paint(canvas, Offset(x(h) - label.width / 2, middle - label.height / 2));
        }
      }

      // the device switches on the full hour
      for (int h = 0; h < 24; h++) {
        final double y = times[d][h] ? high : low;
        canvas.drawLine(Offset(x(h), y), Offset(x(h + 1), y), stroke);

        if (h > 0 && times[d][h] != times[d][h - 1]) {
          canvas.drawLine(Offset(x(h), high), Offset(x(h), low), stroke);
        }
      }

      final TextPainter labelH = _text('H', Colors.red, 0.03 * size.height);
      final TextPainter labelL = _text('L', Colors.blue, 0.03 * size.height);
      labelH.paint(canvas, Offset(5.0, high - labelH.height / 2));
      labelL.paint(canvas, Offset(5.0, low - labelL.height / 2));
    }
  }

  @override
  bool shouldRepaint(WeekSliderPainter other) {
    return locale != other.locale ||
        font != other.font ||
        !const ListEquality<List<bool>>(ListEquality<bool>()).equals(times, other.times);
  }
}
