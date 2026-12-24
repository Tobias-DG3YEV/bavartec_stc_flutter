import 'package:bavartec_stc/i18n.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Input for a password, hidden unless the user wants to see it.
class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, this.onSubmitted});

  final TextEditingController controller;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool visible = false;

  @override
  Widget build(BuildContext context) {
    final MyLocalizations locale = MyLocalizations.of(context);

    return TextField(
      controller: widget.controller,
      obscureText: !visible,
      // keyboards must neither change nor learn it
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: TextInputType.visiblePassword,
      inputFormatters: [LengthLimitingTextInputFormatter(63)],
      onSubmitted: (String _) => widget.onSubmitted?.call(),
      decoration: InputDecoration(
        labelText: locale.password,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          tooltip: locale.showPassword,
          icon: Icon(visible ? Icons.visibility_off : Icons.visibility),
          onPressed: () => setState(() => visible = !visible),
        ),
      ),
    );
  }
}
