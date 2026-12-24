import Flutter
import NetworkExtension

/// The open network "STC-Setup-XXYY" that the controller offers during setup.
final class SetupNetwork {
  private static let prefix = "STC-Setup-"

  private let manager = NEHotspotConfigurationManager.shared

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "bavartec", binaryMessenger: messenger)

    channel.setMethodCallHandler { [self] call, result in
      switch call.method {
      case "joinSetup":
        join(result)
      case "leaveSetup":
        leave()
        result(nil)
      case "useWifi":
        // iOS sends local addresses over the Wi-Fi in any case
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Shows the system's dialog. No error does not mean that the phone is in the
  /// network by now: the app finds out by asking the controller.
  private func join(_ result: @escaping FlutterResult) {
    let configuration = NEHotspotConfiguration(ssidPrefix: Self.prefix)
    configuration.joinOnce = true

    manager.apply(configuration) { error in
      DispatchQueue.main.async {
        result(Self.flutterError(error))
      }
    }
  }

  private static func flutterError(_ error: Error?) -> FlutterError? {
    guard let error = error as NSError? else {
      return nil
    }

    guard error.domain == NEHotspotConfigurationErrorDomain else {
      return FlutterError(code: "failed", message: error.localizedDescription, details: nil)
    }

    switch NEHotspotConfigurationError(rawValue: error.code) {
    case .alreadyAssociated:
      return nil
    case .userDenied:
      return FlutterError(code: "denied", message: error.localizedDescription, details: nil)
    default:
      return FlutterError(code: "failed", message: error.localizedDescription, details: nil)
    }
  }

  /// The phone returns to the user's own network.
  private func leave() {
    manager.getConfiguredSSIDs { [manager] ssids in
      for ssid in ssids where ssid.hasPrefix(Self.prefix) {
        manager.removeConfiguration(forSSID: ssid)
      }
    }
  }
}
