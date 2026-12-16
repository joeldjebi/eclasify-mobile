import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Push FCM : sans GoogleService-Info.plist, Firebase n'est pas initialisé (le push est désactivé)
    if let controller = window?.rootViewController as? FlutterViewController {
      FlutterMethodChannel(name: "com.eclesify/firebase", binaryMessenger: controller.binaryMessenger)
        .setMethodCallHandler { call, result in
          if call.method == "isConfigured" {
            result(Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil)
          } else {
            result(FlutterMethodNotImplemented)
          }
        }
    }
    GeneratedPluginRegistrant.register(with: self)
    // Notifications locales des directs : affichées aussi quand l'app est ouverte
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
