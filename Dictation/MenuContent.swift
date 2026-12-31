import SwiftUI
import AppKit

struct MenuContent: View {
    let appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text("Status: \(appState.status.title)")
        Toggle("Clean up text", isOn: Binding(
            get: { appState.cleanupEnabled },
            set: { appState.cleanupEnabled = $0 }))
        Divider()
        Button("Open Window") {
            openWindow(id: "main")
            NSApp.activate()
        }
        Button("Quit Dictation") {
            NSApp.terminate(nil)
        }
    }
}
