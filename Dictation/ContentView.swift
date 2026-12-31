import SwiftUI

struct ContentView: View {
    let appState: AppState

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: appState.status.icon)
                .font(.system(size: 40))
            Text(appState.status.title)
                .font(.title2)
            Text(appState.hotKeyWorking
                 ? "Press Option+Space in any app"
                 : "Could not register Option+Space")
                .foregroundStyle(.secondary)

            if let duration = appState.lastDuration {
                Text("Last recording: \(duration, specifier: "%.1f") s")
                Button("Play Last Recording") {
                    appState.playLastRecording()
                }
                .disabled(appState.status != .idle)
            }

            if let message = appState.errorMessage {
                Text(message)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .frame(width: 320, height: 280)
    }
}
