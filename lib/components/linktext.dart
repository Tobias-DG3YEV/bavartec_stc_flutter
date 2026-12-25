import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Text of three parts, the middle one of which is a link to the privacy policy.
class PrivacyText extends StatefulWidget {
  const PrivacyText(this.parts, {this.page = 'https://www.bavartec.de/privacy/', super.key});

  final List<String> parts;
  final String page;

  @override
  State<PrivacyText> createState() => _PrivacyTextState();
}

class _PrivacyTextState extends State<PrivacyText> {
  late final TapGestureRecognizer _recognizer = TapGestureRecognizer()..onTap = () => launchUrl(Uri.parse(widget.page));

  @override
  void dispose() {
    _recognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: <TextSpan>[
          TextSpan(text: widget.parts[0].replaceAll('\n', ' ')),
          TextSpan(
            text: widget.parts[1],
            style: TextStyle(color: Theme.of(context).colorScheme.primary, decoration: TextDecoration.underline),
            recognizer: _recognizer,
          ),
          TextSpan(text: widget.parts[2]),
        ],
      ),
    );
  }
}
