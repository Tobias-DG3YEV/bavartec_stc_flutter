import 'dart:async';

import 'package:bavartec_stc/api.dart';
import 'package:bavartec_stc/common.dart';
import 'package:bavartec_stc/components/linktext.dart';
import 'package:bavartec_stc/components/password.dart';
import 'package:bavartec_stc/monitor.dart';
import 'package:bavartec_stc/mqtt.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class MyConfigMQTTPage extends StatefulWidget {
  const MyConfigMQTTPage({super.key});

  @override
  State<MyConfigMQTTPage> createState() => _MyConfigMQTTPageState();
}

class _MyConfigMQTTPageState extends MyState<MyConfigMQTTPage> {
  final TextEditingController serverController = TextEditingController();
  final TextEditingController portController = TextEditingController();
  final TextEditingController userController = TextEditingController();
  final TextEditingController passController = TextEditingController();

  /// The account is at the default server, not at one of the user's own.
  bool provider = true;
  bool busy = false;

  Future<void> _onLoad() async {
    final MQTT? config = await MQTT.load();

    if (config == null) {
      return;
    }

    setState(() {
      provider = config.server == MQTT.defaultServer;
      serverController.text = config.server;
      portController.text = '${config.port ?? ''}';
      userController.text = config.user;
      passController.text = config.pass;
    });
  }

  MQTT _config() {
    return MQTT(
      server: provider ? MQTT.defaultServer : serverController.text.trim(),
      port: provider ? MQTT.defaultPort : int.tryParse(portController.text),
      user: userController.text.trim(),
      pass: passController.text,
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => busy = true);
    await action();
    setState(() => busy = false);
  }

  /// Shows the server's answer. False unless it was 'success'.
  Future<bool> _account(Future<String> Function() action, Map<String, String> texts) async {
    indicate(Light.yellow);
    final String answer = await action();
    toast(texts[answer] ?? texts['no-response']!);
    indicate(answer == 'success' ? Light.green : Light.red);
    return answer == 'success';
  }

  Future<void> _onSubmit() async {
    final MQTT config = _config();
    final String? mistake = config.validate(locale());

    if (mistake != null) {
      toast(mistake);
      return;
    }

    if (provider && !await _account(config.register, locale().apiRegister)) {
      return;
    }

    // a mistyped password would otherwise only show when the user is far from home
    if (!await succeeds(config.check) || !await succeeds(() => Api.configMQTT(config))) {
      return;
    }

    await MQTT.save(config);
    Monitor.instance.ownChange();
    toast(locale().configMQTTOk);
  }

  Future<void> _onReset() async {
    final MQTT config = _config();

    if (provider && config.user.isNotEmpty && await confirm(context, locale().configMQTTGDPRCancel)) {
      if (!mounted || !await _account(config.unregister, locale().apiUnregister)) {
        return;
      }
    }

    // this phone forgets the account even if the device cannot be reached
    await MQTT.save(null);
    serverController.clear();
    portController.clear();
    userController.clear();
    passController.clear();

    if (await succeeds(() => Api.configMQTT(null))) {
      Monitor.instance.ownChange();
      toast(locale().configMQTTOk);
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_onLoad());
  }

  @override
  void dispose() {
    serverController.dispose();
    portController.dispose();
    userController.dispose();
    passController.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController controller, String label, int length, {TextInputType type = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15.0),
      child: TextField(
        controller: controller,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: type,
        inputFormatters: [LengthLimitingTextInputFormatter(length)],
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InputDecorator(
          decoration: InputDecoration(labelText: locale().provider, border: const OutlineInputBorder()),
          child: DropdownButton<bool>(
            value: provider,
            isDense: true,
            isExpanded: true,
            underline: const SizedBox(),
            items: [
              const DropdownMenuItem<bool>(value: true, child: Text(MQTT.defaultServer)),
              DropdownMenuItem<bool>(value: false, child: Text(locale().custom)),
            ],
            onChanged: (bool? value) => setState(() => provider = value!),
          ),
        ),
        const SizedBox(height: 15.0),
        if (!provider) ...<Widget>[
          _field(serverController, locale().server, 253, type: TextInputType.url),
          _field(portController, locale().port, 5, type: TextInputType.number),
        ],
        _field(userController, locale().username, 31),
        PasswordField(controller: passController),
        const SizedBox(height: 15.0),
        if (provider) PrivacyText(locale().configMQTTGDPRSubmit, page: MQTT.privacyPage),
        if (!provider) Text(locale().configMQTTCustom),
        const SizedBox(height: 15.0),
        Center(
          child: OutlinedButton(onPressed: busy ? null : () => _run(_onSubmit), child: Text(locale().submit)),
        ),
        const SizedBox(height: 30.0),
        if (provider) Text(locale().configMQTTGDPRReset.replaceAll('\n', ' ')),
        const SizedBox(height: 15.0),
        Center(
          child: OutlinedButton(onPressed: busy ? null : () => _run(_onReset), child: Text(locale().reset)),
        ),
      ],
    );
  }
}
