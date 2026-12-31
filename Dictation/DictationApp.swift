import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    // Keep running in the menu bar after the window is closed.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

// The FreeFlow logo shown in the menu bar for each status.
extension DictationStatus {
    var menuImage: String {
        switch self {
        case .idle: "MenuIdle"
        case .recording: "MenuRecording"
        case .processing: "MenuProcessing"
        }
    }
}

@main
struct DictationApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    var body: some Scene {
        Window("FreeFlow", id: "main") {
            ContentView(appState: appState)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            MenuContent(appState: appState)
        } label: {
            Image(appState.status.menuImage)
        }
    }
}
