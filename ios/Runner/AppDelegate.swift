import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Today's numbers for the home screen widget, written to the shared app
    // group so the widget can read them without opening the app.
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PracticeJournalWidget")
    else { return }
    let channel = FlutterMethodChannel(
      name: "practice_journal/widget", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "update", let json = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      UserDefaults(suiteName: "group.com.odaryuk.practiceTracker")?.set(json, forKey: "today")
      WidgetCenter.shared.reloadAllTimelines()
      result(nil)
    }
  }
}
