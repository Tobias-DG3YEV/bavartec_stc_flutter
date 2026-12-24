import 'dart:async';

import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:material_ui/material_ui.dart';

/// Entry of a menu: opens the page [route], or runs [action].
class MyIndex {
  const MyIndex(this.route, {this.action});

  final String route;
  final FutureOr<void> Function(BuildContext context)? action;

  void open(BuildContext context) {
    Monitor.instance.indicate(Light.blue);

    if (action case final FutureOr<void> Function(BuildContext context) action) {
      unawaited(Future<void>.sync(() => action(context)));
    } else {
      unawaited(Navigator.of(context).pushNamed(route));
    }
  }
}

class MyIndexPage extends StatefulWidget {
  const MyIndexPage(this.indexes, {super.key});

  final List<MyIndex> indexes;

  @override
  State<MyIndexPage> createState() => _MyIndexPageState();
}

class _MyIndexPageState extends MyState<MyIndexPage> {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final MyIndex index in widget.indexes)
              Padding(
                padding: const EdgeInsets.all(15.0),
                child: OutlinedButton(onPressed: () => index.open(context), child: Text(locale().routes[index.route]!)),
              ),
          ],
        ),
      ),
    );
  }
}
