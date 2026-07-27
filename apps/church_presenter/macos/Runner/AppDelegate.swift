import Cocoa
import FlutterMacOS
import desktop_multi_window

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    FlutterMultiWindowPlugin.setOnWindowCreatedCallback { controller in
      RegisterGeneratedPlugins(registry: controller)

      if let window = controller.view.window {
          // 1. Obliterate macOS Window Decorations
          window.styleMask = [.borderless]
          window.isOpaque = true
          window.backgroundColor = .black
          window.hasShadow = false

          // 2. Elevate to Kiosk Level (Above the Menu Bar and Dock)
          window.level = .screenSaver
          window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

          // 3. ProPresenter Routing: Map directly to physical hardware
          let screens = NSScreen.screens
          if screens.count > 1 {
              // Lock strictly to the FIRST external monitor (Audience)
              let externalScreen = screens[1]
              window.setFrame(externalScreen.frame, display: true)
          } else {
              // Fallback: If no monitor is plugged in, fill the main Mac screen
              if let mainScreen = screens.first {
                  window.setFrame(mainScreen.frame, display: true)
              }
          }
      }
    }
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}