import UIKit
import Flutter
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var vietimeChannelRegistered = false
  private var vietimeLoaded = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    do {
      // Mix remote audio with other apps while still respecting silent mode.
      try AVAudioSession.sharedInstance().setCategory(.ambient)
    } catch {
      NSLog("Failed to configure audio mixing: %@", error.localizedDescription)
    }
    dummyMethodToEnforceBundling();
    let ok = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    setupVietimeChannel()
    return ok
  }

  // With the UIScene life cycle, the FlutterViewController only exists once the scene
  // connects, and FlutterAppDelegate reaches its engine through `window`. A launch URL
  // also arrives with the scene instead of in launchOptions, so forward it to plugins here.
  func sceneWillConnect(window: UIWindow?, launchURL: URL?) {
    self.window = window
    GeneratedPluginRegistrant.register(with: self)
    var launchOptions: [UIApplication.LaunchOptionsKey: Any] = [:]
    if let launchURL = launchURL {
      launchOptions[.url] = launchURL
    }
    _ = super.application(UIApplication.shared, didFinishLaunchingWithOptions: launchOptions)
    setupVietimeChannel()
  }

  private func loadVietimeFramework() -> Bool {
    if vietimeLoaded { return true }
    if NSClassFromString("VTUnikey") != nil {
      vietimeLoaded = true
      return true
    }
    if let fwDir = Bundle.main.privateFrameworksPath {
      let path = (fwDir as NSString).appendingPathComponent("Vietime.framework/Vietime")
      if dlopen(path, RTLD_NOW) != nil && NSClassFromString("VTUnikey") != nil {
        vietimeLoaded = true
        return true
      }
    }
    return false
  }

  private func getSharedUnikey() -> NSObject? {
    guard loadVietimeFramework(),
          let cls = NSClassFromString("VTUnikey") as? NSObject.Type else {
      return nil
    }
    let sel = NSSelectorFromString("sharedInstance")
    guard cls.responds(to: sel),
          let unmanaged = cls.perform(sel) else {
      return nil
    }
    return unmanaged.takeUnretainedValue() as? NSObject
  }

  private func setupVietimeChannel() {
    guard !vietimeChannelRegistered,
          let controller = window?.rootViewController as? FlutterViewController else {
      return
    }
    vietimeChannelRegistered = true
    let channel = FlutterMethodChannel(
      name: "com.vnview.app/vietime",
      binaryMessenger: controller.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "isAvailable":
        result(self.loadVietimeFramework())
      case "reset":
        if let uk = self.getSharedUnikey() {
          let sel = NSSelectorFromString("resetBufferWithPreceedString:")
          if uk.responds(to: sel) {
            _ = uk.perform(sel, with: "")
          }
        }
        result(nil)
      case "processString":
        guard let text = call.arguments as? String,
              let uk = self.getSharedUnikey() else {
          result(nil)
          return
        }
        let sel = NSSelectorFromString("processString:")
        guard uk.responds(to: sel),
              let res = uk.perform(sel, with: text)?.takeUnretainedValue() as? NSObject else {
          result(nil)
          return
        }
        let bs = (res.value(forKey: "backspacesCount") as? Int) ?? 0
        let out = (res.value(forKey: "processedString") as? String) ?? ""
        result(["backspaces": bs, "text": out])
      case "processBackspace":
        guard let uk = self.getSharedUnikey() else {
          result(nil)
          return
        }
        let sel = NSSelectorFromString("processBackspace")
        guard uk.responds(to: sel),
              let res = uk.perform(sel)?.takeUnretainedValue() as? NSObject else {
          result(nil)
          return
        }
        let bs = (res.value(forKey: "backspacesCount") as? Int) ?? 0
        let out = (res.value(forKey: "processedString") as? String) ?? ""
        result(["backspaces": bs, "text": out])
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
    
  public func dummyMethodToEnforceBundling() {
      dummy_method_to_enforce_bundling();
    session_get_rgba(nil, 0);
  }
}
