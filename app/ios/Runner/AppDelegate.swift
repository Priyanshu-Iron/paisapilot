import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // So that a tap on the evening reminder reaches the app.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "paisapilot/backup", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "excludeLedger" else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        let support = try FileManager.default.url(
          for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
        let ledger = support.resolvingSymlinksInPath().appendingPathComponent("ledger", isDirectory: true)
        guard let path = call.arguments as? String,
              URL(fileURLWithPath: path).resolvingSymlinksInPath().path == ledger.path else {
          result(false)
          return
        }
        try LedgerBackup.exclude(directory: ledger)
        result(true)
      } catch {
        result(false)
      }
    }
  }
}

enum LedgerBackup {
  enum ProtectionError: Error { case unprotected }

  // The directory covers files created after this call, including transient
  // SQLite journals. Also mark existing files from earlier installations.
  static func exclude(directory: URL) throws {
    let manager = FileManager.default
    let children = try manager.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: [.isSymbolicLinkKey])
    for var url in [directory] + children {
      guard try url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false else {
        throw ProtectionError.unprotected
      }
      var flags = URLResourceValues()
      flags.isExcludedFromBackup = true
      try url.setResourceValues(flags)
      let fresh = URL(fileURLWithPath: url.path)
      guard try fresh.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true
      else { throw ProtectionError.unprotected }
    }
  }
}
