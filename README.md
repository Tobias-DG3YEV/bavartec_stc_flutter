# Smart Thermo Control app

Android and iPhone app for the BavarTec STC, a box that is wired between a heating
controller and its outdoor sensor. Firmware, wiring and sensor list are in
[bavartec_stc_esp8266](https://github.com/Tobias-DG3YEV/bavartec_stc_esp8266).

The app needs firmware with protocol STC2. It does not talk to older firmware, and says so.

| Page | |
|---|---|
| Config WiFi | Joins the network the box opens after its button was held for 3 s, pairs, and gives it the home Wi-Fi |
| Pair | Adds another phone (up to four) |
| Config Sensor | Finds the sensor type by measuring, shows how to set the switches, checks the result |
| Config MQTT | Remote control over `mqtt.cartain.de` or a server of your own ([stc-server](https://github.com/Tobias-DG3YEV/stc-server)) |
| Control | Day and night temperature, week plan. Directly in the home network, otherwise over MQTT |
| Security | Number of paired phones, event log of the box, remove phones, factory reset |

## Build

Flutter 3.50.4 or newer.

    flutter pub get
    flutter test
    flutter build apk          # Android
    flutter build ios          # iPhone, only on a Mac with Xcode 26

### Android signing

`android/key.properties` (never in git) with `storeFile`, `storePassword`, `keyAlias` and
`keyPassword`. Without it, builds are signed with a debug key and stores refuse them. An
update of the existing store app needs the key it was signed with.

### iPhone signing

1. Open `ios/Runner.xcworkspace` in Xcode, target Runner, *Signing & Capabilities*, and
   choose your team.
2. The bundle id is `com.de.bavartec.stc`, that of the app already published. Only its owner can use it.
   With another Apple account, choose an id of your own.
3. The capability *Hotspot* must be active for the id. The app joins the network of the box
   with it. If your account cannot use it, remove it in Xcode: the app then asks the user to
   join the network in the settings.

The simulator has no Wi-Fi functions; test the setup on a real iPhone.

For the App Store:

* **Encryption.** App Store Connect asks about it, because the app brings its own
  implementation of published algorithms (X25519, HKDF-SHA256, ChaCha20-Poly1305) beside
  that of iOS. Answer the questions yourself; the project does not set
  `ITSAppUsesNonExemptEncryption`.
* **Privacy.** Nothing is used for tracking. The operator of `mqtt.cartain.de` receives the account
  name if the user registers there, and BavarTec message and contact if they send feedback. This is also
  in `ios/Runner/PrivacyInfo.xcprivacy`; the answers in App Store Connect must match.
* **Review.** The reviewers have no box. Describe that, and add a video of the setup.

## Permissions

| | Why |
|---|---|
| iOS: local network | The box is in the home network |
| iOS: hotspot configuration | Joins the setup network of the box; iOS asks each time |
| Android: network and Wi-Fi state | Same. No location permission is needed |

From target SDK 37 (Android 17) on, Android too requires a permission for the local network,
`ACCESS_LOCAL_NETWORK`. Add it when raising the target.

## Tests

`flutter test` checks the cryptography against the reference client of the firmware, and the
logic. With the emulator of the firmware (`tools/emulator/build.sh` there) it also operates the
whole app against the real firmware code:

    STC_EMULATOR=/path/to/stc flutter test
    STC_EMULATOR=... STC_SCREENSHOTS=/existing/directory \
      STC_FONTS=<flutter>/bin/cache/artifacts/material_fonts flutter test test/app_test.dart

With a running `stc-server` and an account on it, `test/server_test.dart` controls the emulated box over
that server. The directory holds the certificate of the authority (`ca.crt`) and a file system for the
box with it (`spiffs.bin`):

    STC_EMULATOR=... STC_SERVER=name:user:password STC_SERVER_CA=/directory flutter test test/server_test.dart

`tools/make_vectors.py` renews the test vectors, `tools/dip_sim.py` checks the switch detection.
