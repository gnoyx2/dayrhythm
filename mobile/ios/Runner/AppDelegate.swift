import Flutter
import UIKit
import UserNotifications
import WatchConnectivity

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let watchSync = PhoneWatchSync()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let watchChannel = FlutterMethodChannel(
      name: "dayrhythm/watch",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    watchChannel.setMethodCallHandler { [watchSync] call, result in
      guard call.method == "sync", let snapshot = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      watchSync.setSnapshot(snapshot)
      result(nil)
    }
  }
}

private final class PhoneWatchSync: NSObject, WCSessionDelegate {
  private var snapshot: String?

  override init() {
    super.init()
    if WCSession.isSupported() {
      WCSession.default.delegate = self
      WCSession.default.activate()
    }
  }

  func setSnapshot(_ value: String) {
    snapshot = value
    send()
  }

  private func send() {
    guard WCSession.isSupported(), let snapshot else { return }
    let session = WCSession.default
    guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else {
      return
    }
    do {
      try session.updateApplicationContext(["profile": snapshot])
    } catch {
      NSLog("Watch profile sync will retry when the watch connection changes.")
    }
  }

  func session(
    _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    DispatchQueue.main.async { self.send() }
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    DispatchQueue.main.async { self.send() }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
  }
}
