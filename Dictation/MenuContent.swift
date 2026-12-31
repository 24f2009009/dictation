import SwiftUI
import AppKit

struct MenuContent: View {
    let appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text("Status: \(appState.status.title)")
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
