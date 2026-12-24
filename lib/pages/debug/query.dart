import 'dart:async';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:material_ui/material_ui.dart';

class MyQueryPage extends StatefulWidget {
  const MyQueryPage({super.key});

  @override
  State<MyQueryPage> createState() => _MyQueryPageState();
}

class _MyQueryPageState extends MyState<MyQueryPage> {
  String? text;

  Future<void> _onRefresh() async {
    final Map<String, String>? data = await attempt(Api.debugQuery);

    if (data != null) {
      setState(() => text = formatQueryString(data));
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_onRefresh());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(text ?? '...'),
        const SizedBox(height: 30.0),
        OutlinedButton(onPressed: _onRefresh, child: Text(locale().refresh)),
      ],
    );
  }
}
