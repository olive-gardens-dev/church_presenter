import Cocoa
import FlutterMacOS
import desktop_multi_window

@main
class AppDelegate: FlutterAppDelegate {
  // Retain the activity token to keep the app permanently awake
  var activity: NSObjectProtocol?

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {

    // 🚨 CRITICAL BROADCAST FIX: Disable macOS App Nap 🚨
    // Prevents the OS from freezing the Dart isolates or dropping MethodChannel
    // messages to projectors when you switch to Chrome or Finder.
    let options: ProcessInfo.ActivityOptions = [.userInitiated, .latencyCritical, .idleSystemSleepDisabled]
    activity = ProcessInfo.processInfo.beginActivity(options: options, reason: "Live Video Presentation")

    FlutterMultiWindowPlugin.setOnWindowCreatedCallback { controller in
      RegisterGeneratedPlugins(registry: controller)

      let channel = FlutterMethodChannel(name: "lefi_native_router", binaryMessenger: controller.engine.binaryMessenger)

      channel.setMethodCallHandler { (call, result) in
          if call.method == "snapToScreen" {
              if let args = call.arguments as? [String: Any],
                 let displayIdNumber = args["displayId"] as? NSNumber,
                 let window = controller.view.window {

                  let displayId = displayIdNumber.uint32Value

                  window.styleMask = [.borderless]
                  window.isOpaque = true
                  window.backgroundColor = .black
                  window.hasShadow = false
                  window.level = .screenSaver
                  window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

                  let targetScreen = NSScreen.screens.first { screen in
                      guard let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
                      return screenNumber.uint32Value == displayId
                  }

                  if let screen = targetScreen {
                      window.setFrame(screen.frame, display: true)
                  } else {
                      if let main = NSScreen.main {
                          window.setFrame(main.frame, display: true)
                      }
                  }
                  result(true)
              } else {
                  result(false)
              }
          }
      }
    }
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}