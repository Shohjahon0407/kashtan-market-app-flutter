import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Ilova ochiq paytda ham bildirishnoma ko'rinsin va bosilganda
    // flutter_local_notifications / firebase_messaging'ga yetib borsin.
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DeliveryPromotion") {
      FlutterMethodChannel(name: "uz.beshkashtan.customer/promotion", binaryMessenger: registrar.messenger())
        .setMethodCallHandler { call, result in
          guard call.method == "device" else { result(FlutterMethodNotImplemented); return }
          result(UIDevice.current.identifierForVendor.map { "ios:" + $0.uuidString })
        }
    }
  }
}
