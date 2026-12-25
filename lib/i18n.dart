import 'package:bavartec_stc/device.dart';
import 'package:bavartec_stc/setup.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class MyLocalizationsDelegate extends LocalizationsDelegate<MyLocalizations> {
  const MyLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => localizedValues.containsKey(locale.languageCode);

  @override
  Future<MyLocalizations> load(Locale locale) {
    return SynchronousFuture<MyLocalizations>(MyLocalizations(locale));
  }

  @override
  bool shouldReload(MyLocalizationsDelegate old) => false;
}

class MyLocalizations {
  MyLocalizations(this.locale);

  final Locale locale;

  static MyLocalizations of(BuildContext context) {
    return Localizations.of<MyLocalizations>(context, MyLocalizations)!;
  }

  dynamic _get() => localizedValues[locale.languageCode];

  String get aboutContent => _get()['about']['content'] as String;

  String get advanced => _get()['advanced'] as String;

  String get again => _get()['again'] as String;

  Map<String, String> get apiRegister => _get()['api']['register'] as Map<String, String>;

  Map<String, String> get apiUnregister => _get()['api']['unregister'] as Map<String, String>;

  String get back => _get()['back'] as String;

  String get cancel => _get()['cancel'] as String;

  String get configMQTTCustom => _get()['config']['mqtt']['custom'] as String;

  String get configMQTTGDPRCancel => _get()['config']['mqtt']['gdpr']['cancel'] as String;

  String get configMQTTGDPRReset => _get()['config']['mqtt']['gdpr']['reset'] as String;

  List<String> get configMQTTGDPRSubmit => _get()['config']['mqtt']['gdpr']['submit'] as List<String>;

  String get configMQTTOk => _get()['config']['mqtt']['ok'] as String;

  String get configSensorChoose => _get()['config']['sensor']['choose'] as String;

  String get configSensorDIP => _get()['config']['sensor']['dip'] as String;

  List<String> get configSensorRecognized => _get()['config']['sensor']['recognized'] as List<String>;

  String get configSensorStart => _get()['config']['sensor']['start'] as String;

  String get configSensorWait => _get()['config']['sensor']['wait'] as String;

  String get configSensorOutdoor => _get()['config']['sensor']['outdoor'] as String;

  String get configSensorWaiting => _get()['config']['sensor']['waiting'] as String;

  String get configSensorSet => _get()['config']['sensor']['set'] as String;

  String get configSensorMismatch => _get()['config']['sensor']['mismatch'] as String;

  String get configSensorAmbiguous => _get()['config']['sensor']['ambiguous'] as String;

  String get configSensorNoMatch => _get()['config']['sensor']['nomatch'] as String;

  String get configSensorVerifying => _get()['config']['sensor']['verifying'] as String;

  String get configSensorVerified => _get()['config']['sensor']['verified'] as String;

  String get configSensorVerifyFail => _get()['config']['sensor']['verifyfail'] as String;

  String get configPairIntro => _get()['config']['pair']['intro'] as String;

  String get configPairOpen => _get()['config']['pair']['open'] as String;

  String get configPairClosed => _get()['config']['pair']['closed'] as String;

  String get configPairButton => _get()['config']['pair']['button'] as String;

  String get configPairForget => _get()['config']['pair']['forget'] as String;

  String get configPairOk => _get()['config']['pair']['ok'] as String;

  String get configPairForgotten => _get()['config']['pair']['forgotten'] as String;

  String get configPairForgetConfirm => _get()['config']['pair']['forget-confirm'] as String;

  String get configWifiOk => _get()['config']['wifi']['ok'] as String;

  String get confirmationRequired => _get()['confirmation']['required'] as String;

  String get confirmationRestart => _get()['confirmation']['restart'] as String;

  String get confirmationUpdate => _get()['confirmation']['update'] as String;

  String get doContinue => _get()['continue'] as String;

  String get custom => _get()['custom'] as String;

  String get done => _get()['done'] as String;

  List<String> get feedbackGDPR => _get()['feedback']['gdpr'] as List<String>;

  String get finish => _get()['finish'] as String;

  String get ok => _get()['ok'] as String;

  String get password => _get()['password'] as String;

  String get port => _get()['port'] as String;

  String get provider => _get()['provider'] as String;

  String get refresh => _get()['refresh'] as String;

  String get reset => _get()['reset'] as String;

  Map<String, String> get routes => _get()['routes'] as Map<String, String>;

  String get save => _get()['save'] as String;

  String get sensor => _get()['sensor'] as String;

  String get server => _get()['server'] as String;

  String get showPassword => _get()['show-password'] as String;

  String get ssid => _get()['ssid'] as String;

  String get start => _get()['start'] as String;

  String get stop => _get()['stop'] as String;

  String get submit => _get()['submit'][''] as String;

  String get submitFail => _get()['submit']['fail'] as String;

  String get submitOk => _get()['submit']['ok'][''] as String;

  String get submitOkLocal => _get()['submit']['ok']['local'] as String;

  String get submitOkRemote => _get()['submit']['ok']['remote'] as String;

  String get unknown => _get()['unknown'] as String;

  String get username => _get()['username'] as String;

  String get validatePass => _get()['validate']['pass'] as String;

  String get validateInsecure => _get()['validate']['insecure'] as String;

  String get validatePort => _get()['validate']['port'] as String;

  String get validateServer => _get()['validate']['server'] as String;

  String get validateUser => _get()['validate']['user'] as String;

  String get aboutApp => _get()['about']['app'] as String;

  String get aboutDevice => _get()['about']['device'] as String;

  String get configPairPaired => _get()['config']['pair']['paired'] as String;

  String get configWifiChoose => _get()['config']['wifi']['choose'] as String;

  String get configWifiConnecting => _get()['config']['wifi']['connecting'] as String;

  String get configWifiDenied => _get()['config']['wifi']['denied'] as String;

  String get configWifiFailed => _get()['config']['wifi']['failed'] as String;

  String get configWifiIntro => _get()['config']['wifi']['intro'] as String;

  String get configWifiJoin => _get()['config']['wifi']['join'] as String;

  String get configWifiManual => _get()['config']['wifi']['manual'] as String;

  String get configWifiNotfound => _get()['config']['wifi']['notfound'] as String;

  String get configWifiOther => _get()['config']['wifi']['other'] as String;

  String get configWifiRefused => _get()['config']['wifi']['refused'] as String;

  String get configWifiScanning => _get()['config']['wifi']['scanning'] as String;

  String get configWifiTimeout => _get()['config']['wifi']['timeout'] as String;

  String get configWifiWaiting => _get()['config']['wifi']['waiting'] as String;

  String get controlDay => _get()['control']['day'] as String;

  String get controlNight => _get()['control']['night'] as String;

  String get feedbackContact => _get()['feedback']['contact'] as String;

  String get feedbackMessage => _get()['feedback']['message'] as String;

  String get feedbackTitle => _get()['feedback']['title'] as String;

  String get securityFactory => _get()['security']['factory'] as String;

  String get securityFactoryConfirm => _get()['security']['factory-confirm'] as String;

  String get securityFactoryOk => _get()['security']['factory-ok'] as String;

  String get securityForgetAll => _get()['security']['forget-all'] as String;

  String get securityForgetAllConfirm => _get()['security']['forget-all-confirm'] as String;

  String get securityLog => _get()['security']['log'] as String;

  String get securityNew => _get()['security']['new'] as String;

  String get securityPhones => _get()['security']['phones'] as String;

  String get securityShow => _get()['security']['show'] as String;

  String get statusDevice => _get()['status']['device'] as String;

  String get statusRemote => _get()['status']['remote'] as String;

  String get statusOn => _get()['status']['on'] as String;

  String get statusOff => _get()['status']['off'] as String;

  String get statusWait => _get()['status']['wait'] as String;

  List<String> get securityEvents => _get()['security']['events'] as List<String>;

  String problem(Problem problem) {
    final String text = _get()['problem'][problem.name] as String;
    return problem == Problem.notFound && SetupNetwork.isIOS ? '$text ${_get()['problem']['local-network']}' : text;
  }

  List<String> get weekdays => _get()['weekdays'] as List<String>;
}

const Map<String, dynamic> localizedValues = <String, dynamic>{
  'en': {
    'about': {
      'app': "App version",
      'device': "Device firmware",
      'content': """
Developed and imported by
BavarTec UG (haftungsbeschränkt),
Kapellenweg 10 D, 94575 Windorf, Germany
E-Mail: bavartec@gmail.com
Web: https://www.bavartec.de""",
    },
    'advanced': "Advanced",
    'again': "Again",
    'api': {
      'register': {
        'no-response': "no response",
        'password-invalid': "password invalid; must be 8-32 ASCII characters (letters, digits, special symbols)",
        'server-full': "the server accepts no new accounts at the moment",
        'success': "registration completed",
        'try-later': "too many attempts, please try again later",
        'username-conflict': "username already taken or password wrong",
        'username-invalid': "username invalid; must be 8-31 letters and/or digits",
      },
      'unregister': {
        'no-response': "no response",
        'success': "registration canceled",
        'try-later': "too many attempts, please try again later",
        'unknown-username': "username not registered",
        'wrong-password': "wrong password",
      },
    },
    'back': "Back",
    'cancel': "Cancel",
    'config': {
      'mqtt': {
        'custom': """
Remote control over a server of your own: install "stc-server" on a computer with Debian, create an account there, and enter it here.""",
        'gdpr': {
          'cancel': """
Do you wish to withdraw your consent and delete your account on the server?""",
          'reset': """
When resetting this form, you can withdraw your consent to the processing of your data,
in the context of the usage of our MQTT server, if such was previously given.""",
          'submit': [
            """
By submitting this form, you're giving your consent to the processing of your data,
in the context of the usage of our MQTT server, on the basis of Art. 6 para. 1 lit. a GDPR.
Please refer to our """,
            "privacy policy",
            " for more information on how we process data.",
          ],
        },
        'ok': "MQTT config successful",
      },
      'pair': {
        'button': "Pair",
        'closed': "Hold the device button for 3 seconds.",
        'forget': "Remove this phone",
        'forget-confirm': "Remove the pairing with this phone? You will need to pair again to control the device.",
        'forgotten': "Pairing removed",
        'intro': """
The device only accepts commands from phones that are paired with it, up to four of them.
To pair, hold the button on the device for 3 seconds, until the LED flashes quickly, then tap "Pair" within 2 minutes.
Make sure that nobody else is using the network to pair at the same moment.""",
        'ok': "Pairing successful",
        'open': "The device is ready. Tap \"Pair\" now.",
        'paired': "This phone is paired.",
      },
      'sensor': {
        'ambiguous': "Several sensors fit. Please choose yours:",
        'choose': """
What is the outside temperature?
Hint: Read the outside sensor temperature off your heater.""",
        'dip': "Set the switches as shown:",
        'mismatch': "The readings do not fit the switch positions shown. Please check the switches.",
        'nomatch': "No sensor fits this temperature. Check the temperature and the switches, then start again.",
        'outdoor': "Outside temperature shown on your heater (°C)",
        'set': "I have set the switches",
        'verified': "Measurement confirmed.",
        'verifyfail': "The measurement does not fit yet. Check that the switches are set as shown.",
        'verifying': "Checking the measurement ...",
        'waiting': "Waiting for the switches to be changed ...",
        'recognized': ["Your temperature sensor was recognized as ", ""],
        'start': """
Smart Thermo Control is compatible with a great variety of temperature sensors.
For the device to work properly, the exact type must first be determined.
In what follows, you will be asked to set the switches below as shown in each case.""",
        'wait': "Please wait a moment ...",
      },
      'wifi': {
        'choose': "Which network should the device use?",
        'connecting': "The device is connecting ...",
        'denied': "Without your consent the app cannot join the network of the device. You can also do it by hand:",
        'failed': "The phone did not find the network of the device. Is its LED flashing quickly? You can also connect by hand:",
        'intro': """
Hold the button on the device for 3 seconds, until the LED flashes quickly.
For 5 minutes, the device then opens a Wi-Fi network of its own, "STC-Setup-...", over which this app sets it up.""",
        'join': "Connect to the device",
        'manual': """
Open the Wi-Fi settings of this phone, connect to "STC-Setup-..." (no password) and return to this app.
If the phone reports that this network has no internet, stay connected.""",
        'notfound': "The device cannot find this network. It needs a 2.4 GHz network.",
        'ok': "The device is connected to your Wi-Fi",
        'other': "Other network",
        'refused': "Your Wi-Fi refused the device. Is the password right?",
        'scanning': "The device is looking for Wi-Fi networks ...",
        'timeout':
            "No answer from the device. If its LED is now lit steadily or off, it is connected; otherwise start again.",
        'waiting': "Waiting for the device ...",
      },
    },
    'confirmation': {
      'required': "Confirmation required",
      'restart': "Confirm to restart device firmware?",
      'update': "Confirm to update device firmware?",
    },
    'continue': "Continue",
    'control': {'day': "Heating hours", 'night': "Other hours"},
    'custom': "Custom",
    'done': "Done",
    'feedback': {
      'contact': "How can we reach you? (optional)",
      'message': "Your message",
      'title': "Contact us",
      'gdpr': [
        """
By submitting this form, you're giving your consent to the processing of your data,
so that we can process your request, on the basis of Art. 6 para. 1 lit. a GDPR.
Please refer to our """,
        "privacy policy",
        " for more information on how we process data.",
      ],
    },
    'finish': "Finish",
    'ok': "OK",
    'password': "Password",
    'problem': {
      'local-network': "On an iPhone or iPad, also check that this app may use the local network: Settings > Privacy & Security > Local Network.",
      'locked': "Too many failed attempts. The device blocks this phone for up to 15 minutes.",
      'mqttDevice': "Open the app once on the same Wi-Fi network as the device before using remote control",
      'mqttCertificate': "The certificate of the server is not valid for this address",
      'mqttFailed': "No connection to the MQTT server",
      'mqttLogin': "The server refuses this username or password",
      'mqttMissing': "Device not in reach, and remote control (MQTT) is not set up",
      'notFound': "Device not found. Is it switched on, and is this phone on the same Wi-Fi network?",
      'pairingClosed': "The device does not accept new phones now. Hold its button for 3 seconds.",
      'pairingFailed': "Pairing failed, please try again",
      'refused': "The device refused these values",
      'tooOld': "The firmware of the device is too old for this app and must be updated first",
      'unpaired': "This phone is not paired with the device. Open Config > Pair.",
      'unsupported': "This firmware does not support that",
      'untrusted': "The answer did not come from your device",
    },
    'provider': "Provider",
    'port': "Port",
    'refresh': "Refresh",
    'reset': "Reset",
    'routes': {
      '/': "BavarTec STC",
      '/about': "About Us",
      '/config': "Config",
      '/config/mqtt': "Config MQTT",
      '/config/pair': "Pair",
      '/config/sensor': "Config Sensor",
      '/config/security': "Security",
      '/config/wifi': "Config WiFi",
      '/control': "Control",
      '/debug': "Debug",
      '/debug/listen': "Listen",
      '/debug/query': "Query",
      '/feedback': "Feedback",
      '/legal/licenses': "Licenses",
      '/legal/privacy': "Privacy",
      '/restart': "Restart",
      '/update': "Update",
    },
    'security': {
      'events': [
        "Factory reset",
        "Setup opened with the button",
        "Phone paired",
        "Phone removed",
        "Blocked after failed attempts",
        "Wi-Fi changed",
        "MQTT changed",
        "Sensor changed",
        "Firmware updated",
        "Firmware update rejected",
      ],
      'factory': "Factory reset",
      'factory-confirm': "Erase all settings, the Wi-Fi password and all paired phones from the device? It must be set up again afterwards.",
      'factory-ok': "The device is being reset",
      'forget-all': "Remove all phones",
      'forget-all-confirm': "Remove every phone, including this one, for example after losing a phone? You can then pair again with the button on the device.",
      'log': "Events on the device",
      'new': "New security events on the device",
      'phones': "Paired phones",
      'show': "Show",
    },
    'save': "Save",
    'sensor': "Sensor",
    'server': "Server",
    'show-password': "Show password",
    'ssid': "SSID",
    'start': "Start",
    'status': {
      'device': "Device",
      'remote': "Remote control",
      'on': "connected",
      'off': "not connected",
      'wait': "connecting",
    },
    'stop': "Stop",
    'submit': {
      '': "Submit",
      'fail': "submit failed, please try again",
      'ok': {'': "submit successful", 'local': "local submit successful", 'remote': "MQTT submit successful"},
    },
    'unknown': "Unknown",
    'username': "Username",
    'validate': {
      'insecure': "unencrypted connections are only allowed to a server on your own network; use port 8883",
      'pass': "password must not be empty",
      'port': "port must be a number from 1 to 65535",
      'server': "server must be a domain or IP address",
      'user': "username must not be empty and must not contain / + #",
    },
    'weekdays': ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],
  },
  'de': {
    'about': {
      'app': "App-Version",
      'device': "Geräte-Firmware",
      'content': """
Entwickelt und importiert durch
BavarTec UG (haftungsbeschränkt),
Kapellenweg 10 D, 94575 Windorf, Deutschland
E-Mail: bavartec@gmail.com
Web: https://www.bavartec.de""",
    },
    'advanced': "Erweitert",
    'again': "Nochmal",
    'api': {
      'register': {
        'no-response': "Keine Antwort",
        'password-invalid': "Passwort ungültig; muss 8-32 ASCII Zeichen sein (Buchstaben, Ziffern, Sonderzeichen)",
        'server-full': "Der Server nimmt zurzeit keine neuen Konten an",
        'success': "Registrierung abgeschlossen",
        'try-later': "Zu viele Versuche, bitte später erneut versuchen",
        'username-conflict': "Nutzername bereits vergeben oder Passwort falsch",
        'username-invalid': "Nutzername ungültig; muss 8-31 Buchstaben und/oder Ziffern sein",
      },
      'unregister': {
        'no-response': "Keine Antwort",
        'success': "Registrierung aufgehoben",
        'try-later': "Zu viele Versuche, bitte später erneut versuchen",
        'unknown-username': "Nutzername nicht registriert",
        'wrong-password': "Falsches Passwort",
      },
    },
    'back': "Zurück",
    'cancel': "Abbrechen",
    'config': {
      'mqtt': {
        'custom': """
Fernsteuerung über einen eigenen Server: Installieren Sie "stc-server" auf einem Rechner mit Debian, legen Sie dort ein Konto an und tragen Sie es hier ein.""",
        'gdpr': {
          'cancel': """
Möchten Sie Ihre Einwilligung widerrufen und Ihr Konto auf dem Server löschen?""",
          'reset': """
Beim Zurücksetzen dieses Formulars können Sie Ihre Einwilligung zur Verarbeitung Ihrer Daten widerrufen,
im Rahmen der Nutzung unseres MQTT-Servers, falls eine solche zuvor abgegeben wurde.""",
          'submit': [
            """
Durch das Absenden dieses Formulars geben Sie Ihre Einwilligung zur Verarbeitung Ihrer Daten ab,
im Rahmen der Nutzung unseres MQTT-Servers, auf der Grundlage von Art. 6 Abs. 1 lit. a DSGVO.
Bitte entnehmen Sie unserer """,
            "Datenschutzerklärung",
            " weitere Informationen dazu, wie wir Daten verarbeiten.",
          ],
        },
        'ok': "Konfiguration MQTT erfolgreich",
      },
      'pair': {
        'button': "Koppeln",
        'closed': "Halten Sie die Taste am Gerät 3 Sekunden gedrückt.",
        'forget': "Dieses Smartphone entfernen",
        'forget-confirm': "Kopplung mit diesem Smartphone entfernen? Zum Steuern des Geräts müssen Sie erneut koppeln.",
        'forgotten': "Kopplung entfernt",
        'intro': """
Das Gerät nimmt nur Befehle von Smartphones an, die mit ihm gekoppelt sind, höchstens vier.
Halten Sie zum Koppeln die Taste am Gerät 3 Sekunden gedrückt, bis die LED schnell blinkt, und tippen Sie innerhalb von 2 Minuten auf "Koppeln".
Achten Sie darauf, dass nicht gleichzeitig jemand anderes im Netzwerk koppelt.""",
        'ok': "Kopplung erfolgreich",
        'open': "Das Gerät ist bereit. Tippen Sie jetzt auf \"Koppeln\".",
        'paired': "Dieses Smartphone ist gekoppelt.",
      },
      'sensor': {
        'ambiguous': "Mehrere Fühler passen. Bitte wählen Sie Ihren:",
        'choose': """
Welche Temperatur hat es gerade draußen?
Hinweis: Lesen Sie die Außenfühlertemperatur an Ihrer Heizung ab.""",
        'dip': "Stellen Sie die Schalter wie dargestellt ein:",
        'mismatch': "Die Messwerte passen nicht zu den gezeigten Schalterstellungen. Bitte prüfen Sie die Schalter.",
        'nomatch':
            "Kein Fühler passt zu dieser Temperatur. Prüfen Sie Temperatur und Schalter und beginnen Sie erneut.",
        'outdoor': "Außentemperatur laut Heizung (°C)",
        'set': "Schalter sind eingestellt",
        'verified': "Messung bestätigt.",
        'verifyfail': "Die Messung passt noch nicht. Prüfen Sie, ob die Schalter wie dargestellt eingestellt sind.",
        'verifying': "Messung wird geprüft ...",
        'waiting': "Warte auf Änderung der Schalter ...",
        'recognized': ["Ihr Außenfühler wurde als ", " erkannt."],
        'start': """
Smart Thermo Control ist kompatibel mit einer großen Vielzahl an Außenfühlern.
Damit das Gerät richtig arbeiten kann, muss zunächst der genaue Typ ermittelt werden.
Im folgenden werden Sie aufgefordert, die untenstehenden Schalter wie jeweils gezeigt einzustellen.""",
        'wait': "Bitte einen kurzen Moment Geduld ...",
      },
      'wifi': {
        'choose': "Welches Netzwerk soll das Gerät verwenden?",
        'connecting': "Das Gerät verbindet sich ...",
        'denied': "Ohne Ihre Zustimmung kann die App dem Netzwerk des Geräts nicht beitreten. Sie können es auch von Hand tun:",
        'failed': "Das Smartphone hat das Netzwerk des Geräts nicht gefunden. Blinkt die LED schnell? Sie können sich auch von Hand verbinden:",
        'intro': """
Halten Sie die Taste am Gerät 3 Sekunden gedrückt, bis die LED schnell blinkt.
Das Gerät öffnet dann für 5 Minuten ein eigenes WLAN, "STC-Setup-...", über das diese App es einrichtet.""",
        'join': "Mit dem Gerät verbinden",
        'manual': """
Öffnen Sie die WLAN-Einstellungen dieses Smartphones, verbinden Sie sich mit "STC-Setup-..." (ohne Passwort) und kehren Sie zu dieser App zurück.
Falls das Smartphone meldet, dass dieses Netzwerk kein Internet hat, bleiben Sie verbunden.""",
        'notfound': "Das Gerät findet dieses Netzwerk nicht. Es benötigt ein Netzwerk mit 2,4 GHz.",
        'ok': "Das Gerät ist mit Ihrem WLAN verbunden",
        'other': "Anderes Netzwerk",
        'refused': "Ihr WLAN hat das Gerät abgewiesen. Stimmt das Passwort?",
        'scanning': "Das Gerät sucht nach WLAN-Netzwerken ...",
        'timeout': "Keine Antwort vom Gerät. Blinkt seine LED nicht mehr schnell, ist es verbunden; sonst beginnen Sie erneut.",
        'waiting': "Warte auf das Gerät ...",
      },
    },
    'confirmation': {
      'required': "Bestätigung erforderlich",
      'restart': "Bestätigen, die Geräte-Firmware neuzustarten?",
      'update': "Bestätigen, die Geräte-Firmware zu aktualisieren?",
    },
    'continue': "Weiter",
    'control': {'day': "Heizzeit", 'night': "Übrige Zeit"},
    'custom': "Benutzerdefiniert",
    'done': "Erledigt",
    'feedback': {
      'contact': "Wie erreichen wir Sie? (optional)",
      'message': "Ihre Nachricht",
      'title': "Kontakt",
      'gdpr': [
        """
Durch das Absenden dieses Formulars geben Sie Ihre Einwilligung zur Verarbeitung Ihrer Daten ab,
damit wir Ihre Anfrage bearbeiten können, auf der Grundlage von Art. 6 Abs. 1 lit. a DSGVO.
Bitte entnehmen Sie unserer """,
        "Datenschutzerklärung",
        " weitere Informationen dazu, wie wir Daten verarbeiten.",
      ],
    },
    'finish': "Fertig",
    'ok': "OK",
    'password': "Passwort",
    'problem': {
      'local-network': "Prüfen Sie auf iPhone und iPad auch, ob diese App das lokale Netzwerk nutzen darf: Einstellungen > Datenschutz & Sicherheit > Lokales Netzwerk.",
      'locked': "Zu viele Fehlversuche. Das Gerät sperrt dieses Smartphone für bis zu 15 Minuten.",
      'mqttDevice': "Öffnen Sie die App vor der Fernsteuerung einmal im selben WLAN wie das Gerät",
      'mqttCertificate': "Das Zertifikat des Servers ist für diese Adresse nicht gültig",
      'mqttFailed': "Keine Verbindung zum MQTT-Server",
      'mqttLogin': "Der Server lehnt Nutzername oder Passwort ab",
      'mqttMissing': "Gerät nicht erreichbar, und die Fernsteuerung (MQTT) ist nicht eingerichtet",
      'notFound': "Gerät nicht gefunden. Ist es eingeschaltet und dieses Smartphone im selben WLAN?",
      'pairingClosed': "Das Gerät nimmt gerade keine neuen Smartphones an. Halten Sie seine Taste 3 Sekunden gedrückt.",
      'pairingFailed': "Kopplung fehlgeschlagen, bitte erneut versuchen",
      'refused': "Das Gerät hat diese Werte abgelehnt",
      'tooOld': "Die Firmware des Geräts ist zu alt für diese App und muss zuerst aktualisiert werden",
      'unpaired': "Dieses Smartphone ist nicht mit dem Gerät gekoppelt. Öffnen Sie Konfiguration > Koppeln.",
      'unsupported': "Diese Firmware unterstützt das nicht",
      'untrusted': "Die Antwort kam nicht von Ihrem Gerät",
    },
    'provider': "Anbieter",
    'port': "Port",
    'refresh': "Aktualisieren",
    'reset': "Zurücksetzen",
    'routes': {
      '/': "BavarTec STC",
      '/about': "Über Uns",
      '/config': "Konfiguration",
      '/config/mqtt': "Konfiguration MQTT",
      '/config/pair': "Koppeln",
      '/config/sensor': "Konfiguration Sensor",
      '/config/security': "Sicherheit",
      '/config/wifi': "Konfiguration WLAN",
      '/control': "Steuerung",
      '/debug': "Debug",
      '/debug/listen': "Listen",
      '/debug/query': "Query",
      '/feedback': "Feedback",
      '/legal/licenses': "Lizenzen",
      '/legal/privacy': "Datenschutz",
      '/restart': "Neustart",
      '/update': "Update",
    },
    'security': {
      'events': [
        "Auf Werkseinstellungen zurückgesetzt",
        "Einrichtung per Taste geöffnet",
        "Smartphone gekoppelt",
        "Smartphone entfernt",
        "Sperre nach Fehlversuchen",
        "WLAN geändert",
        "MQTT geändert",
        "Fühler geändert",
        "Firmware aktualisiert",
        "Firmware-Update abgelehnt",
      ],
      'factory': "Werkseinstellungen",
      'factory-confirm': "Alle Einstellungen, das WLAN-Passwort und alle gekoppelten Smartphones im Gerät löschen? Es muss danach neu eingerichtet werden.",
      'factory-ok': "Das Gerät wird zurückgesetzt",
      'forget-all': "Alle Smartphones entfernen",
      'forget-all-confirm': "Alle Smartphones entfernen, auch dieses, etwa nach dem Verlust eines Smartphones? Danach können Sie mit der Taste am Gerät neu koppeln.",
      'log': "Ereignisse am Gerät",
      'new': "Neue Sicherheitsereignisse am Gerät",
      'phones': "Gekoppelte Smartphones",
      'show': "Anzeigen",
    },
    'save': "Speichern",
    'sensor': "Sensor",
    'server': "Server",
    'show-password': "Passwort anzeigen",
    'ssid': "SSID",
    'start': "Start",
    'status': {
      'device': "Gerät",
      'remote': "Fernsteuerung",
      'on': "verbunden",
      'off': "nicht verbunden",
      'wait': "wird verbunden",
    },
    'stop': "Stop",
    'submit': {
      '': "Senden",
      'fail': "Senden fehlgeschlagen, bitte erneut versuchen",
      'ok': {'': "Senden erfolgreich", 'local': "Senden lokal erfolgreich", 'remote': "Senden über MQTT erfolgreich"},
    },
    'unknown': "Unbekannt",
    'username': "Nutzername",
    'validate': {
      'insecure':
          "Unverschlüsselte Verbindungen sind nur zu einem Server im eigenen Netzwerk erlaubt; verwenden Sie Port 8883",
      'pass': "Passwort darf nicht leer sein",
      'port': "Port muss eine Zahl von 1 bis 65535 sein",
      'server': "Server muss eine Domain oder IP-Adresse sein",
      'user': "Nutzername darf nicht leer sein und kein / + # enthalten",
    },
    'weekdays': ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"],
  },
};

final List<Locale> supportedLocales = [for (final String code in localizedValues.keys) Locale(code)];
