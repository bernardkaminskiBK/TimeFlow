import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let controller = window?.rootViewController as! FlutterViewController
    let screenAwakeChannel = FlutterMethodChannel(
      name: "timeflow/screen_awake",
      binaryMessenger: controller.binaryMessenger
    )
    screenAwakeChannel.setMethodCallHandler { call, result in
      guard call.method == "setEnabled" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let enabled = call.arguments as? Bool else {
        result(
          FlutterError(
            code: "invalid_argument",
            message: "Expected a boolean value",
            details: nil
          )
        )
        return
      }
      UIApplication.shared.isIdleTimerDisabled = enabled
      result(nil)
    }
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
