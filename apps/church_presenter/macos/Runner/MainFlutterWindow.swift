// import Cocoa
// import FlutterMacOS
//
// class MainFlutterWindow: NSWindow {
//   override func awakeFromNib() {
//     let flutterViewController = FlutterViewController()
//     let windowFrame = self.frame
//     self.contentViewController = flutterViewController
//     self.setFrame(windowFrame, display: true)
//
//     // 🚨 THE FIX: This hides the native title bar and merges the traffic lights into the app
//     self.titleVisibility = .hidden
//     self.titlebarAppearsTransparent = true
//     self.styleMask.insert(.fullSizeContentView)
//
//     RegisterGeneratedPlugins(registry: flutterViewController)
//
//     super.awakeFromNib()
//   }
// }


// uncomment above code and delete below code if the projector windowFrame size is not proper
import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {

  var obsDefeaterTimer: Timer?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.styleMask.insert(.fullSizeContentView)

    RegisterGeneratedPlugins(registry: flutterViewController)

    // =========================================================================
    // 🚨 OBS DEFEATER: Automatically elevate ALL secondary projector windows
    // =========================================================================
    obsDefeaterTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
        guard let self = self else { return }

        for window in NSApplication.shared.windows {
            // If the window is NOT the main Presenter window, it's a Projector!
            // Force it to the absolute maximum hardware level to crush OBS.
            if window != self {
                // 🚨 THE COMPILER FIX: Hardcode the Z-Index to 10000.
                // OBS sits around 1000. This mathematically outranks it and bypasses the CGWindowLevelKey error.
                window.level = NSWindow.Level(rawValue: 10000)
                window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            }
        }
    }

    let channel = FlutterMethodChannel(name: "lefi_interface", binaryMessenger: flutterViewController.engine.binaryMessenger)
    channel.setMethodCallHandler { (call, result) in
        result(nil)
    }

    let fallbackChannel = FlutterMethodChannel(name: "lefi_native_router", binaryMessenger: flutterViewController.engine.binaryMessenger)
    fallbackChannel.setMethodCallHandler { (call, result) in
        result(nil)
    }
    // =========================================================================

    super.awakeFromNib()
  }

  deinit {
      obsDefeaterTimer?.invalidate()
  }
}