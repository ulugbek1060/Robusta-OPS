import Flutter
import UIKit
import YandexMapsMobile

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Yandex MapKit key from Info.plist (YandexMapKitApiKey =
    // $(YANDEX_MAPKIT_API_KEY), set in Flutter/Secrets.xcconfig, which is not
    // in git). Must be set before any map is shown. See docs/mobile-map-section.md.
    let mapKitKey = Bundle.main.object(forInfoDictionaryKey: "YandexMapKitApiKey") as? String ?? ""
    YMKMapKit.setApiKey(mapKitKey)
    YMKMapKit.sharedInstance()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
