import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/components/linktext.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:material_ui/material_ui.dart';

class MyFeedbackPage extends StatefulWidget {
  const MyFeedbackPage({super.key});

  @override
  State<MyFeedbackPage> createState() => _MyFeedbackPageState();
}

class _MyFeedbackPageState extends MyState<MyFeedbackPage> {
  final TextEditingController messageController = TextEditingController();
  final TextEditingController contactController = TextEditingController();

  bool busy = false;

  Future<void> _onSubmit() async {
    setState(() => busy = true);
    indicate(Light.yellow);

    final bool success = await Api.submitFeedback(messageController.text, contactController.text);

    indicate(success ? Light.green : Light.red);
    setState(() => busy = false);

    if (!mounted) {
      return;
    }

    toast(success ? locale().submitOk : locale().submitFail);

    if (success) {
      _onReset();
    }
  }

  void _onReset() {
    messageController.clear();
    contactController.clear();
  }

  @override
  void dispose() {
    messageController.dispose();
    contactController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(locale().feedbackTitle, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 20.0),
        TextField(
          minLines: 4,
          maxLines: 10,
          controller: messageController,
          decoration: InputDecoration(labelText: locale().feedbackMessage, border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 10.0),
        TextField(
          controller: contactController,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.mail),
            labelText: locale().feedbackContact,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 20.0),
        PrivacyText(locale().feedbackGDPR),
        const SizedBox(height: 20.0),
        ListenableBuilder(
          listenable: messageController,
          builder: (BuildContext context, Widget? _) {
            return Wrap(
              alignment: WrapAlignment.center,
              spacing: 20.0,
              runSpacing: 10.0,
              children: <Widget>[
                OutlinedButton(
                  onPressed: busy || messageController.text.trim().isEmpty ? null : _onSubmit,
                  child: Text(locale().submit),
                ),
                OutlinedButton(onPressed: _onReset, child: Text(locale().reset)),
              ],
            );
          },
        ),
      ],
    );
  }
}
