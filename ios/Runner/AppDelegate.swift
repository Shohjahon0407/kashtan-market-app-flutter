import AuthenticationServices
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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "TelegramLogin") {
      TelegramLoginHandler.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ProductLink") {
      ProductLinkHandler.register(with: registrar)
    }
  }
}

/// Ilovaga kelgan Universal Link'larni Dart'ga uzatadi. Qaysi havola kimniki
/// ekanini voris klass `accept` da aytadi.
class UniversalLinkHandler: NSObject, FlutterStreamHandler, FlutterSceneLifeCycleDelegate {
  private var sink: FlutterEventSink?
  /// Dart hali tinglamayotganda (ilova havola bilan ochildi) kelgan qiymatlar.
  private var pending: [String] = []

  /// `true` — havola shu klassniki, boshqalar va Flutter unga tegmaydi.
  func accept(_ url: URL) -> Bool { false }

  final func emit(_ value: String) {
    if let sink = sink { sink(value) } else { pending.append(value) }
  }

  // MARK: FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    sink = events
    pending.forEach { events($0) }
    pending.removeAll()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  // MARK: Universal Link

  /// Ilova yopiq edi va havola bilan ochildi.
  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    guard let activities = connectionOptions?.userActivities else { return false }
    return activities.contains { take($0) }
  }

  /// Ilova fonda edi.
  func scene(_ scene: UIScene, continue userActivity: NSUserActivity) -> Bool {
    take(userActivity)
  }

  private func take(_ activity: NSUserActivity) -> Bool {
    guard activity.activityType == NSUserActivityTypeBrowsingWeb,
      let url = activity.webpageURL, url.scheme == "https"
    else { return false }
    return accept(url)
  }
}

/// Ulashilgan mahsulot havolasi: `https://api.beshkashtan.uz/p/<uuid>`.
/// Android'dagi `ProductLinkActivity` bilan bir xil qoida.
/// Dart tomoni: `lib/core/platform/product_link_bridge.dart`.
final class ProductLinkHandler: UniversalLinkHandler {
  static func register(with registrar: FlutterPluginRegistrar) {
    let handler = ProductLinkHandler()
    FlutterEventChannel(
      name: "uz.beshkashtan.customer/product_link_events", binaryMessenger: registrar.messenger()
    ).setStreamHandler(handler)
    registrar.addSceneDelegate(handler)
  }

  override func accept(_ url: URL) -> Bool {
    guard url.host == "api.beshkashtan.uz" else { return false }
    let parts = url.pathComponents  // ["/", "p", "<uuid>"]
    guard parts.count >= 2, parts[1] == "p" else { return false }
    // Id buzuq bo'lsa ilova shunchaki ochiladi.
    if parts.count == 3, let id = UUID(uuidString: parts[2]) {
      emit(id.uuidString.lowercased())
    }
    return true
  }
}

/// «Telegram orqali kirish»: Telegram qaytargan Universal Link'ni
/// (`https://app<id>-login.tg.dev?code=...`) Dart'ga uzatadi. Telegram
/// o'rnatilmagan bo'lsa kirish sahifasini tizim oynasida ochadi.
/// Dart tomoni: `lib/core/platform/telegram_login_bridge.dart`.
final class TelegramLoginHandler: UniversalLinkHandler, ASWebAuthenticationPresentationContextProviding {
  private var webSession: ASWebAuthenticationSession?

  static func register(with registrar: FlutterPluginRegistrar) {
    let handler = TelegramLoginHandler()
    let messenger = registrar.messenger()
    FlutterEventChannel(
      name: "uz.beshkashtan.customer/telegram_login_events", binaryMessenger: messenger
    ).setStreamHandler(handler)
    FlutterMethodChannel(
      name: "uz.beshkashtan.customer/telegram_login", binaryMessenger: messenger
    ).setMethodCallHandler { call, result in
      guard call.method == "webLogin" else { result(FlutterMethodNotImplemented); return }
      handler.webLogin(call.arguments, result: result)
    }
    registrar.addSceneDelegate(handler)
  }

  override func accept(_ url: URL) -> Bool {
    guard let host = url.host, host.hasSuffix("-login.tg.dev") else { return false }
    emit(url.absoluteString)
    return true
  }

  // MARK: Telegram o'rnatilmagan — ilova ichidagi kirish oynasi

  private func webLogin(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let args = arguments as? [String: String],
      let url = args["url"].flatMap({ URL(string: $0) }),
      let host = args["host"], let path = args["path"]
    else {
      result(FlutterError(code: "bad_args", message: nil, details: nil))
      return
    }
    // `https` qaytish havolasini bu oyna faqat iOS 17.4+ da ushlay oladi.
    guard #available(iOS 17.4, *) else {
      result(FlutterError(code: "unavailable", message: nil, details: nil))
      return
    }
    webSession?.cancel()
    let session = ASWebAuthenticationSession(
      url: url, callback: .https(host: host, path: path)
    ) { [weak self] callbackURL, error in
      DispatchQueue.main.async {
        self?.webSession = nil
        if let callbackURL = callbackURL {
          result(callbackURL.absoluteString)
        } else {
          let cancelled = (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin
          result(
            FlutterError(code: cancelled ? "cancelled" : "failed", message: nil, details: nil))
        }
      }
    }
    session.presentationContextProvider = self
    webSession = session
    // `false` bo'lsa ham yakuniy blok chaqiriladi (xato bilan).
    session.start()
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow } ?? ASPresentationAnchor()
  }
}
