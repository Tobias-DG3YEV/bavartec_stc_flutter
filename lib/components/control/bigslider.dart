import 'dart:math';

import 'package:bavartec_stc/common.dart';
import 'package:material_ui/material_ui.dart';

/// Round temperature dial. The small mark shows the value in effect.
class BigSlider extends StatefulWidget {
  const BigSlider({
    super.key,
    required this.isHType,
    required this.min,
    required this.max,
    required this.oldValue,
    required this.newValue,
    required this.label,
    required this.onChanged,
  });

  final bool isHType;

  final double min;
  final double max;

  final double oldValue;
  final double newValue;

  /// For screen readers.
  final String label;

  final ValueChanged<double> onChanged;

  @override
  State<BigSlider> createState() => _BigSliderState();
}

class _BigSliderState extends MyState<BigSlider> {
  static const double _step = 0.5;

  /// From the middle of the dial, whose radius is 1.
  Offset _polar(Offset global) => toLocal(global) * 2.0 - const Offset(1.0, 1.0);

  void _onDrag(Offset global, bool start) {
    final Offset pointer = _polar(global);
    final double angle = atan2(pointer.dx, -pointer.dy) / (0.75 * pi); // -1..1 over the scale
    _set(widget.min + (widget.max - widget.min) * (angle + 1.0) / 2.0);
  }

  void _set(double value) {
    final double rounded = (value.clamp(widget.min, widget.max) / _step).round() * _step;

    if (rounded != widget.newValue) {
      widget.onChanged(rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final double value = widget.newValue;

    return Semantics(
      slider: true,
      label: widget.label,
      value: '$value °C',
      increasedValue: '${min(value + _step, widget.max)} °C',
      decreasedValue: '${max(value - _step, widget.min)} °C',
      onIncrease: () => _set(value + _step),
      onDecrease: () => _set(value - _step),
      child: DragArea(
        hit: (Offset global) => _polar(global).distance <= 1.0,
        onDrag: _onDrag,
        onEnd: () {},
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: AspectRatio(
            aspectRatio: 1.0,
            child: CustomPaint(
              painter: BigSliderPainter(
                isHType: widget.isHType,
                min: widget.min,
                max: widget.max,
                oldValue: widget.oldValue,
                newValue: value,
                font: DefaultTextStyle.of(context).style,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BigSliderPainter extends CustomPainter {
  BigSliderPainter({
    required this.isHType,
    required this.min,
    required this.max,
    required this.oldValue,
    required this.newValue,
    required this.font,
  });

  final bool isHType;

  final double min;
  final double max;
  final double oldValue;
  final double newValue;

  final TextStyle font;

  Offset _handlePos(Size size, double angle) {
    return size.center(Offset.zero).translate(cos(angle) * size.width / 2, sin(angle) * size.width / 2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2.0);

    final Paint coldLight = Paint()
      ..color = Colors.blue.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    final Paint warmLight = Paint()
      ..color = Colors.red.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    if (isHType) {
      warmLight.color = Colors.red.withValues(alpha: 0.25);
      coldLight.color = Colors.grey[200]!;
    } else {
      warmLight.color = Colors.blue.withValues(alpha: 0.25);
      coldLight.color = Colors.grey[200]!;
    }

    final Paint cold = Paint()
      ..color = Colors.blue
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final Paint warm = Paint()
      ..color = Colors.red
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (isHType) {
      warm.color = Colors.red;
      cold.color = Colors.red;
    } else {
      warm.color = Colors.blue;
      cold.color = Colors.blue;
    }

    final Paint handle = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.fill;
    if (isHType) {
      handle.color = Colors.red;
    } else {
      handle.color = Colors.blue;
    }

    final Paint background = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final double start = -1.25 * pi;
    final double end = 0.25 * pi;
    final double oldProgress = (oldValue - min) / (max - min);
    final double newProgress = (newValue - min) / (max - min);
    final double oldAngle = start + 1.5 * pi * oldProgress;
    final double newAngle = start + 1.5 * pi * newProgress;

    canvas.drawArc(rect, start, newAngle - start, true, warmLight);
    canvas.drawArc(rect, newAngle, end - newAngle, true, coldLight);
    canvas.drawArc(rect, start, oldAngle - start, false, cold);
    canvas.drawArc(rect, oldAngle, end - oldAngle, false, warm);

    final Offset oldHandlePos = _handlePos(size, oldAngle);
    final Offset newHandlePos = _handlePos(size, newAngle);
    canvas.drawCircle(oldHandlePos, 6.0, handle);
    canvas.drawCircle(newHandlePos, 12.0, handle);
    canvas.drawCircle(newHandlePos, 10.0, background);

    canvas.drawCircle(size.center(Offset.zero), 0.275 * size.width, background);

    final Color textColor = Color.lerp(Colors.blue, Colors.red, newProgress)!;
    final TextStyle textStyle = font.copyWith(color: textColor, height: 1.0, fontSize: 0.125 * size.width);

    final TextSpan span = TextSpan(style: textStyle, text: '$newValue°C');
    final TextPainter tp = TextPainter(text: span, textDirection: TextDirection.ltr);
    tp.layout();

    final Offset textPos = size.center(Offset.zero).translate(-tp.size.width / 2, -tp.size.height / 2);
    tp.paint(canvas, textPos);

    if (isHType) {
      final Color textColor = Colors.red;
      final TextStyle textStyle = font.copyWith(color: textColor, height: 1.0, fontSize: 0.080 * size.width);

      final TextSpan span = TextSpan(style: textStyle, text: 'H');
      final TextPainter tp = TextPainter(text: span, textDirection: TextDirection.ltr);
      tp.layout();

      final Offset textPos = Offset(newHandlePos.dx - tp.size.width / 2, newHandlePos.dy - tp.size.height / 2);
      tp.paint(canvas, textPos);
    } else {
      final Color textColor = Colors.blue;
      final TextStyle textStyle = font.copyWith(color: textColor, height: 1.0, fontSize: 0.080 * size.width);

      final TextSpan span = TextSpan(style: textStyle, text: 'L');
      final TextPainter tp = TextPainter(text: span, textDirection: TextDirection.ltr);
      tp.layout();

      final Offset textPos = Offset(newHandlePos.dx - tp.size.width / 2 + 1, newHandlePos.dy - tp.size.height / 2);
      tp.paint(canvas, textPos);
    }
  }

  @override
  bool shouldRepaint(BigSliderPainter other) {
    return isHType != other.isHType ||
        font != other.font ||
        min != other.min ||
        max != other.max ||
        oldValue != other.oldValue ||
        newValue != other.newValue;
  }
}
