import AVFoundation
import Flutter
import UIKit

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

    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ClickLensInfo") else { return }
    let channel = FlutterMethodChannel(name: "click/lenses", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "rear":
        // Prefer a continuous camera session. AVFoundation chooses the best
        // constituent for the current focal length, light and focus distance.
        for kind: AVCaptureDevice.DeviceType in [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera] {
          if let camera = AVCaptureDevice.default(kind, for: .video, position: .back) {
            result(camera.uniqueID)
            return
          }
        }
        result(nil)
      case "scale":
        guard let id = call.arguments as? String, let camera = AVCaptureDevice(uniqueID: id) else {
          result(nil)
          return
        }
        let primary = [1.0] + camera.virtualDeviceSwitchOverVideoZoomFactors.map { $0.doubleValue }
        let multiplier: Double
        if #available(iOS 18.0, *) {
          multiplier = Double(camera.displayVideoZoomFactorMultiplier)
        } else if let wide = camera.constituentDevices.firstIndex(where: { $0.deviceType == .builtInWideAngleCamera }), wide < primary.count {
          multiplier = 1 / primary[wide]
        } else {
          multiplier = 1
        }
        var stops = primary
        if #available(iOS 16.0, *) {
          stops += camera.activeFormat.secondaryNativeResolutionZoomFactors.map { Double($0) }
        }
        result(["multiplier": multiplier, "stops": stops])
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
