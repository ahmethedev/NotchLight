import SwiftUI

@main
struct NotchLightApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuView(settings: LightSettings.shared)
        } label: {
            MenuBarIcon(settings: LightSettings.shared)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuBarIcon: View {
    let settings: LightSettings

    var body: some View {
        Image(systemName: settings.isOn ? "lightbulb.max.fill" : "lightbulb")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        LightController.shared.start()
        // `open -a NotchLight --args --on` starts with the light already on.
        if CommandLine.arguments.contains("--on") {
            LightSettings.shared.isOn = true
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        LightController.shared.shutdown()
    }
}
