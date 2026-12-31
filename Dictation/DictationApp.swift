import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    // Keep running in the menu bar after the window is closed.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct DictationApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    var body: some Scene {
        Window("Dictation", id: "main") {
            ContentView(appState: appState)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            MenuContent(appState: appState)
        } label: {
            Image(systemName: appState.status.icon)
        }
    }
}
