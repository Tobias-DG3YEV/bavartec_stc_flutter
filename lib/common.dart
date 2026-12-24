import 'dart:async';

import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/i18n.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

const double kelvin = 273.15;

String formatQueryString(Map<String, String> data) {
  return [for (final MapEntry<String, String>(:String key, :String value) in data.entries) '$key: $value'].join('\n');
}

class Regex {
  static const String _label = '[a-z0-9]([a-z0-9-]*[a-z0-9])?';
  static const String _byte = '(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])';

  /// A domain name, whose last part is not a number, or an IPv4 address.
  static final RegExp server = RegExp(
    '^(($_label\\.)+[a-z]([a-z0-9-]*[a-z0-9])?|($_byte\\.){3}$_byte)\$',
    caseSensitive: false,
  );
}

void showToast(BuildContext context, String text, {String? action, VoidCallback? onAction}) {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(text),
      action: SnackBarAction(
        label: action ?? MyLocalizations.of(context).ok,
        onPressed: onAction ?? messenger.hideCurrentSnackBar,
      ),
      // long enough to read
      duration: Duration(milliseconds: 2000 + 50 * text.length),
      persist: false,
    ),
  );
}

Future<bool> confirm(BuildContext context, String text) async {
  final MyLocalizations locale = MyLocalizations.of(context);
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        title: Text(locale.confirmationRequired),
        content: SingleChildScrollView(child: Text(text)),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(locale.cancel)),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text(locale.ok)),
        ],
      );
    },
  );
  return confirmed ?? false;
}

abstract class MyState<T extends StatefulWidget> extends State<T> {
  Timer? _poll;
  late MyLocalizations _locale;

  /// Still valid when an answer arrives after the page was left.
  MyLocalizations locale() => _locale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _locale = MyLocalizations.of(context);
  }

  /// Answers of the controller often arrive after the page was left.
  @override
  void setState(VoidCallback fn) {
    if (mounted) {
      super.setState(fn);
    }
  }

  void toast(String text) {
    if (mounted) {
      showToast(context, text);
    }
  }

  void indicate(Light light) => Monitor.instance.indicate(light);

  void indicateNull() => indicate(Light.blue);

  /// Runs [action] with the status light on. Null means that it failed; the
  /// reason was then shown, unless [quiet].
  Future<R?> attempt<R extends Object>(Future<R> Function() action, {bool quiet = false}) async {
    indicate(Light.yellow);

    try {
      final R result = await action();
      indicate(Light.green);
      return result;
    } on StcException catch (e) {
      indicate(Light.red);

      if (!quiet && mounted) {
        toast(locale().problem(e.problem));
      }

      return null;
    }
  }

  /// [attempt] for actions without a result.
  Future<bool> succeeds(Future<void> Function() action, {bool quiet = false}) async {
    return await attempt<bool>(() async {
          await action();
          return true;
        }, quiet: quiet) ??
        false;
  }

  /// Runs [action] now and [pause] after each time it returned true, never twice
  /// at once, not in the background, and only while the page is there.
  void poll(Duration pause, Future<bool> Function() action) {
    void schedule(Duration delay) {
      _poll?.cancel();
      _poll = Timer(delay, () async {
        if ((Monitor.instance.paused || await action()) && mounted) {
          schedule(pause);
        }
      });
    }

    schedule(Duration.zero);
  }

  void stopPolling() => _poll?.cancel();

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }

  void navigate(String route) {
    indicateNull();
    unawaited(Navigator.of(context).pushNamed(route));
  }

  /// Position within this widget: 0..1 in both directions.
  Offset toLocal(Offset global) {
    final RenderBox box = context.findRenderObject()! as RenderBox;
    final Offset local = box.globalToLocal(global);
    return Offset(local.dx / box.size.width, local.dy / box.size.height);
  }
}

/// Reports a finger on [child] from the first touch on, without the page
/// scrolling away under it. Touches where [hit] is false are left to the page.
class DragArea extends StatelessWidget {
  const DragArea({super.key, required this.hit, required this.onDrag, required this.onEnd, required this.child});

  final bool Function(Offset global) hit;
  final void Function(Offset global, bool start) onDrag;
  final VoidCallback onEnd;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory>{
        _DragRecognizer: GestureRecognizerFactoryWithHandlers<_DragRecognizer>(
          _DragRecognizer.new,
          (_DragRecognizer recognizer) => recognizer.area = this,
        ),
      },
      child: child,
    );
  }
}

/// Claims the finger at once and follows it until it is lifted.
class _DragRecognizer extends OneSequenceGestureRecognizer {
  DragArea? area;
  int? _pointer;

  @override
  String get debugDescription => 'drag area';

  // a second finger would make the value jump
  @override
  bool isPointerAllowed(PointerDownEvent event) {
    return _pointer == null && area!.hit(event.position) && super.isPointerAllowed(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    resolve(GestureDisposition.accepted);
    area!.onDrag(event.position, true);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      area!.onDrag(event.position, false);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      area!.onEnd();
    }

    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _pointer = null;
}
