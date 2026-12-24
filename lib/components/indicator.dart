import 'package:bavartec_stc/i18n.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:material_ui/material_ui.dart';

/// The light in the title bar: the last action, otherwise the best connection.
/// Holding it (or a screen reader) tells the state in words.
class StatusLight extends StatelessWidget {
  const StatusLight({super.key});

  static const Map<Light, Color> _colors = {
    Light.red: Color(0xffff0000),
    Light.yellow: Color(0xffffff00),
    Light.green: Color(0xff00ff00),
  };

  @override
  Widget build(BuildContext context) {
    final MyLocalizations locale = MyLocalizations.of(context);
    final Monitor monitor = Monitor.instance;

    String state(Light light) {
      return switch (light) {
        Light.green => locale.statusOn,
        Light.yellow => locale.statusWait,
        _ => locale.statusOff,
      };
    }

    return ListenableBuilder(
      listenable: monitor,
      builder: (BuildContext context, Widget? _) {
        return Tooltip(
          message: '${locale.statusDevice}: ${state(monitor.device)}\n${locale.statusRemote}: ${state(monitor.mqtt)}',
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              width: 20.0,
              height: 20.0,
              decoration: BoxDecoration(
                color: _colors[monitor.light],
                shape: BoxShape.circle,
                border: Border.all(width: 2.0),
              ),
            ),
          ),
        );
      },
    );
  }
}
