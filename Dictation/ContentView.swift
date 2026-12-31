import SwiftUI

// The pages listed in the left navigation bar.
enum Page: String, CaseIterable, Identifiable {
    case home = "Home"
    case models = "Models"
    case shortcuts = "Shortcuts"

    var id: Self { self }

    var icon: String {
        switch self {
        case .home: "house"
        case .models: "cpu"
        case .shortcuts: "keyboard"
        }
    }
}

struct ContentView: View {
    let appState: AppState
    @State private var page: Page = .home

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: $page) { item in
                Label(item.rawValue, systemImage: item.icon).tag(item)
            }
            .navigationSplitViewColumnWidth(170)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            VStack(alignment: .leading, spacing: 14) {
                Text(page.rawValue).font(.title.bold())
                switch page {
                case .home: home
                case .models: models
                case .shortcuts: shortcuts
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: 760, height: 480)
    }

    @ViewBuilder
    private var home: some View {
        HStack {
            Label(appState.status.title, systemImage: appState.status.icon)
                .font(.headline)
            Spacer()
            if appState.lastDuration != nil {
                Button(appState.isPlaying ? "Stop Playback" : "Play Last Recording") {
                    if appState.isPlaying {
                        appState.stopPlayback()
                    } else {
                        appState.playLastRecording()
                    }
                }
                .disabled(appState.status != .idle)
            }
        }

        if appState.modelState != .ready {
            Button("Set up the speech model") { page = .models }
        }

        Text(timings)
            .font(.callout)
            .foregroundStyle(.secondary)

        GroupBox("Latest transcript") {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(appState.transcript.isEmpty ? "Nothing yet" : appState.transcript)
                    if !appState.rawTranscript.isEmpty {
                        Divider()
                        Text("Original: \(appState.rawTranscript)")
                            .foregroundStyle(.secondary)
                    }
                }
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }
            .frame(maxHeight: .infinity)
        }

        if let message = appState.errorMessage {
            Text(message).foregroundStyle(.red)
        }
    }

    private var timings: String {
        var parts: [String] = []
        if let seconds = appState.lastDuration {
            parts.append(String(format: "Audio %.1f s", seconds))
        }
        if let seconds = appState.transcriptionSeconds {
            parts.append(String(format: "Transcribed in %.2f s", seconds))
        }
        if let seconds = appState.cleanupSeconds {
            parts.append(String(format: "Cleaned up in %.2f s", seconds))
        }
        return parts.joined(separator: "  ·  ")
    }

    @ViewBuilder
    private var models: some View {
        GroupBox("Speech to text (Parakeet)") {
            modelRow(appState.modelState) { appState.prepareModel() }
        }

        GroupBox("Text cleanup (Qwen)") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Clean up text", isOn: Binding(
                    get: { appState.cleanupEnabled },
                    set: { appState.cleanupEnabled = $0 }))
                .toggleStyle(.switch)
                if appState.cleanupEnabled {
                    modelRow(appState.cleanupState) { appState.prepareCleanup() }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(6)
        }
    }

    private var shortcuts: some View {
        VStack(alignment: .leading, spacing: 12) {
            shortcutRow("Hold to talk", .hold)
            shortcutRow("Press to start and stop", .toggle)
            Text("Use a single modifier key, or a combination with ⌘, ⌥ or ⌃. Escape cancels.")
                .foregroundStyle(.secondary)
            Button("Reset to Defaults") { appState.resetShortcuts() }
            if let error = appState.shortcutError {
                Text(error).foregroundStyle(.red)
            }
        }
        .onDisappear { appState.cancelShortcutChange() }
    }

    private func shortcutRow(_ title: String, _ action: ShortcutAction) -> some View {
        HStack {
            Text(title).frame(width: 180, alignment: .leading)
            Text(appState.capturing == action ? "Press keys…" : appState.shortcuts[action]?.name ?? "")
                .frame(width: 140, alignment: .leading)
            Button("Change") { appState.changeShortcut(action) }
        }
    }

    private func modelRow(_ state: ModelState, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            switch state {
            case .notDownloaded:
                Button("Download Model", action: action)
            case .downloading(let fraction):
                ProgressView("Downloading…", value: min(max(fraction, 0), 1))
            case .loading:
                ProgressView("Preparing…")
            case .ready:
                Label("Ready", systemImage: "checkmark.circle")
            case .failed(let reason):
                Text(reason).foregroundStyle(.red)
                Button("Try Again", action: action)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6)
    }
}
