import 'dart:async';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:material_ui/material_ui.dart';

/// Who may use the device and what happened to it.
class MyConfigSecurityPage extends StatefulWidget {
  const MyConfigSecurityPage({super.key});

  @override
  State<MyConfigSecurityPage> createState() => _MyConfigSecurityPageState();
}

class _MyConfigSecurityPageState extends MyState<MyConfigSecurityPage> {
  String? phones;
  List<LogEntry> log = const [];
  int seen = 0;
  bool busy = false;

  Future<void> _onLoad() async {
    final int? seen = await Monitor.seenEvents();

    await succeeds(() async {
      final Map<String, String> settings = await Api.debugQuery();
      final List<LogEntry> log = await Api.log();

      setState(() {
        phones = settings['pairs'];
        this.log = log;
        this.seen = seen ?? 0;
      });
      await Monitor.markSeen(log);
    });
  }

  @override
  void initState() {
    super.initState();
    unawaited(_onLoad());
  }

  Future<void> _run(String question, Future<void> Function() action, String done) async {
    if (!await confirm(context, question)) {
      return;
    }

    setState(() => busy = true);

    if (await succeeds(action)) {
      Monitor.instance.ownChange();
      setState(() {
        phones = null;
        log = const [];
      });
      toast(done);
    }

    setState(() => busy = false);
  }

  String _time(DateTime? time) {
    if (time == null) {
      return '';
    }

    final MaterialLocalizations material = MaterialLocalizations.of(context);
    final String clock = material.formatTimeOfDay(
      TimeOfDay.fromDateTime(time),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return '${material.formatShortDate(time)}, $clock';
  }

  @override
  Widget build(BuildContext context) {
    final List<String> events = locale().securityEvents;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('${locale().securityPhones}: ${phones ?? '...'}', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10.0),
        OutlinedButton(
          onPressed: busy
              ? null
              : () =>
                    _run(locale().securityForgetAllConfirm, () => Api.forget(all: true), locale().configPairForgotten),
          child: Text(locale().securityForgetAll),
        ),
        const SizedBox(height: 10.0),
        OutlinedButton(
          onPressed: busy
              ? null
              : () => _run(locale().securityFactoryConfirm, Api.factoryReset, locale().securityFactoryOk),
          child: Text(locale().securityFactory),
        ),
        const SizedBox(height: 30.0),
        Text(locale().securityLog, style: Theme.of(context).textTheme.titleMedium),
        for (final LogEntry entry in log)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              entry.event >= 1 && entry.event <= events.length ? events[entry.event - 1] : '? ${entry.event}',
              style: TextStyle(fontWeight: entry.number > seen ? FontWeight.bold : FontWeight.normal),
            ),
            trailing: Text(_time(entry.time)),
          ),
      ],
    );
  }
}
