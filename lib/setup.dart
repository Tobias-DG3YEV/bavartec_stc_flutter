import 'dart:io';

import 'package:flutter/services.dart';

enum JoinResult {
  joined,

  /// The user said no.
  denied,

  /// This phone or system version cannot do it: the user joins by hand.
  unavailable,

  failed,
}

/// Brings the phone into the open network "STC-Setup-XXYY" that the controller
/// opens during setup, and back. Native part: SetupNetwork.swift / SetupNetwork.kt.
class SetupNetwork {
  static const MethodChannel _channel = MethodChannel('bavartec');

  static final bool isIOS = Platform.isIOS;

  static Future<JoinResult> join() async {
    try {
      await _channel.invokeMethod<void>('joinSetup');
      return JoinResult.joined;
    } on PlatformException catch (e) {
      return switch (e.code) {
        'denied' => JoinResult.denied,
        'unavailable' => JoinResult.unavailable,
        _ => JoinResult.failed,
      };
    } on MissingPluginException {
      return JoinResult.unavailable;
    }
  }

  /// After the user joined by hand: Android would rather use mobile data than a
  /// Wi-Fi without internet.
  static Future<void> useWifi() => _tell('useWifi');

  static Future<void> leave() => _tell('leaveSetup');

  static Future<void> _tell(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on PlatformException {
      // the phone finds its way back on its own
    } on MissingPluginException {
      // a test
    }
  }
}
