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

            Divider()
            modelSection
            Toggle("Clean up text", isOn: Binding(
                get: { appState.cleanupEnabled },
                set: { appState.cleanupEnabled = $0 }))
            .toggleStyle(.switch)
            if appState.cleanupEnabled {
                cleanupSection
            }
            Divider()

            if let duration = appState.lastDuration {
                Text("Last recording: \(duration, specifier: "%.1f") s")
                Button(appState.isPlaying ? "Stop Playback" : "Play Last Recording") {
                    if appState.isPlaying {
                        appState.stopPlayback()
                    } else {
                        appState.playLastRecording()
                    }
                }
                .disabled(appState.status != .idle)
            }

            if let seconds = appState.transcriptionSeconds {
                Text("Transcribed in \(seconds, specifier: "%.2f") s")
                    .foregroundStyle(.secondary)
            }

            if let seconds = appState.cleanupSeconds {
                Text("Cleaned up in \(seconds, specifier: "%.2f") s")
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(appState.transcript)
                    if !appState.rawTranscript.isEmpty {
                        Text("Original: \(appState.rawTranscript)")
                            .foregroundStyle(.secondary)
                    }
                }
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let message = appState.errorMessage {
                Text(message)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .frame(width: 380, height: 620)
    }

    @ViewBuilder
    private var cleanupSection: some View {
        switch appState.cleanupState {
        case .notDownloaded:
            Button("Download Cleanup Model") { appState.prepareCleanup() }
        case .downloading(let fraction):
            ProgressView("Downloading cleanup model…", value: min(max(fraction, 0), 1))
        case .loading:
            ProgressView("Preparing cleanup model…")
        case .ready:
            Label("Cleanup model ready", systemImage: "checkmark.circle")
        case .failed(let reason):
            Text(reason).foregroundStyle(.red)
            Button("Try Again") { appState.prepareCleanup() }
        }
    }

    @ViewBuilder
    private var modelSection: some View {
        switch appState.modelState {
        case .notDownloaded:
            Button("Download Speech Model") { appState.prepareModel() }
        case .downloading(let fraction):
            ProgressView("Downloading speech model…", value: min(max(fraction, 0), 1))
        case .loading:
            ProgressView("Preparing speech model…")
        case .ready:
            Label("Speech model ready", systemImage: "checkmark.circle")
        case .failed(let reason):
            Text(reason).foregroundStyle(.red)
            Button("Try Again") { appState.prepareModel() }
        }
    }
}
