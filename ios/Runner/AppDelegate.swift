import CoreLocation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let headingStream = TrueHeadingStream()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "TrueHeadingStream") {
      FlutterEventChannel(
        name: "quran_app/true_heading",
        binaryMessenger: registrar.messenger()
      ).setStreamHandler(headingStream)
    }
  }
}

private final class TrueHeadingStream: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
  private let location = CLLocationManager()
  private var sink: FlutterEventSink?

  override init() {
    super.init()
    location.delegate = self
    location.headingFilter = 1
    location.desiredAccuracy = kCLLocationAccuracyKilometer
  }

  func onListen(withArguments arguments: Any?, eventSink: @escaping FlutterEventSink)
    -> FlutterError? {
    guard CLLocationManager.headingAvailable(),
      location.authorizationStatus == .authorizedWhenInUse ||
        location.authorizationStatus == .authorizedAlways
    else {
      eventSink(nil)
      return nil
    }
    sink = eventSink
    location.startUpdatingLocation()
    location.startUpdatingHeading()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    location.stopUpdatingHeading()
    location.stopUpdatingLocation()
    sink = nil
    return nil
  }

  func locationManager(_ manager: CLLocationManager, didUpdateHeading heading: CLHeading) {
    let orientation = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }?.interfaceOrientation
    switch orientation {
    case .landscapeLeft: manager.headingOrientation = .landscapeRight
    case .landscapeRight: manager.headingOrientation = .landscapeLeft
    case .portraitUpsideDown: manager.headingOrientation = .portraitUpsideDown
    default: manager.headingOrientation = .portrait
    }
    if heading.headingAccuracy >= 0 && heading.trueHeading >= 0 {
      sink?(heading.trueHeading)
    } else {
      sink?(nil)
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    sink?(nil)
  }
}
