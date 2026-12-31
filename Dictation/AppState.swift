import AVFoundation
import Foundation
import FluidAudio
import Observation

enum DictationStatus {
    case idle, recording, processing

    var title: String {
        switch self {
        case .idle: "Idle"
        case .recording: "Recording"
        case .processing: "Processing"
        }
    }

    var icon: String {
        switch self {
        case .idle: "mic"
        case .recording: "record.circle.fill"
        case .processing: "hourglass"
        }
    }
}

enum ModelState: Equatable {
    case notDownloaded
    case downloading(Double)
    case loading
    case ready
    case failed(String)
}

@MainActor
@Observable
final class AppState {
    private(set) var status: DictationStatus = .idle
    private(set) var shortcuts: [ShortcutAction: Shortcut] = [
        .toggle: AppState.saved(.toggle) ?? .defaultToggle,
        .hold: AppState.saved(.hold) ?? .defaultHold
    ]
    private(set) var capturing: ShortcutAction?
    private(set) var shortcutError: String?
    private(set) var lastDuration: TimeInterval?
    private(set) var errorMessage: String?
    private(set) var isPlaying = false
    private(set) var modelState: ModelState = .notDownloaded
    private(set) var transcript = ""
    private(set) var transcriptionSeconds: Double?
    private(set) var cleanupState: ModelState = .notDownloaded
    private(set) var cleanupSeconds: Double?
    // What Parakeet heard, kept only when cleanup changed it.
    private(set) var rawTranscript = ""

    var cleanupEnabled = UserDefaults.standard.bool(forKey: "cleanupEnabled") {
        didSet {
            UserDefaults.standard.set(cleanupEnabled, forKey: "cleanupEnabled")
            if cleanupEnabled, Cleaner.isModelDownloaded() { prepareCleanup() }
        }
    }

    @ObservationIgnored private let hotKeys = HotKeyManager()
    @ObservationIgnored private var holding = false
    @ObservationIgnored private let recorder = AudioRecorder()
    @ObservationIgnored private var isStarting = false
    @ObservationIgnored private let transcriber = Transcriber()
    @ObservationIgnored private let cleaner = Cleaner()

    init() {
        hotKeys.onPress = { [weak self] action in
            if action == .hold { self?.holdPressed() } else { self?.toggle() }
        }
        hotKeys.onRelease = { [weak self] action in
            if action == .hold { self?.holdReleased() }
        }
        hotKeys.onCancelHold = { [weak self] in self?.holdCancelled() }
        registerShortcuts()
        TextInserter.requestAccess()
        recorder.onPlaybackFinished = { [weak self] in self?.isPlaying = false }
        // Already downloaded on an earlier run: load it right away.
        if Transcriber.isModelDownloaded() { prepareModel() }
        if cleanupEnabled, Cleaner.isModelDownloaded() { prepareCleanup() }
    }

    func prepareModel() {
        switch modelState {
        case .downloading, .loading, .ready: return
        case .notDownloaded, .failed: break
        }
        modelState = Transcriber.isModelDownloaded() ? .loading : .downloading(0)

        Task {
            do {
                try await transcriber.prepare { progress in
                    Task { @MainActor [weak self] in self?.show(progress.fractionCompleted, progress.phase) }
                }
                modelState = .ready
            } catch {
                modelState = .failed(error.localizedDescription)
            }
        }
    }

    func prepareCleanup() {
        switch cleanupState {
        case .downloading, .loading, .ready: return
        case .notDownloaded, .failed: break
        }
        cleanupState = Cleaner.isModelDownloaded() ? .loading : .downloading(0)

        Task {
            do {
                try await cleaner.prepare { fraction in
                    Task { @MainActor [weak self] in self?.showCleanup(fraction) }
                }
                cleanupState = .ready
            } catch {
                cleanupState = .failed(error.localizedDescription)
            }
        }
    }

    private func showCleanup(_ fraction: Double) {
        guard case .downloading = cleanupState else { return }
        cleanupState = fraction < 1 ? .downloading(fraction) : .loading
    }

    func toggle() {
        // Ignore the hotkey while the last recording is being transcribed.
        guard status != .processing else { return }

        // Pressing toggle during a hold switches to hands-free.
        if holding {
            holding = false
            if recorder.isRecording { return }
        }

        if recorder.isRecording {
            finishRecording()
        } else {
            Task { await startRecording() }
        }
    }

    private func holdPressed() {
        guard status == .idle, !isStarting else { return }
        holding = true
        Task { await startRecording(forHold: true) }
    }

    private func holdReleased() {
        guard holding else { return }
        holding = false
        if recorder.isRecording { finishRecording() }
    }

    private func holdCancelled() {
        guard holding else { return }
        holding = false
        if recorder.isRecording { discardRecording() }
    }

    private func discardRecording() {
        _ = recorder.stop()
        lastDuration = nil
        status = .idle
        SoundFeedback.recordingStopped()
    }

    private func finishRecording() {
        let duration = recorder.stop()
        SoundFeedback.recordingStopped()
        status = .idle
        // An accidental tap isn't worth transcribing.
        guard duration >= 0.3 else {
            lastDuration = nil
            return
        }
        lastDuration = duration
        transcript = ""
        rawTranscript = ""
        transcriptionSeconds = nil
        cleanupSeconds = nil
        if modelState == .ready {
            status = .processing
            Task { await transcribe() }
        } else {
            errorMessage = "The speech model isn't ready, so there is no transcript"
        }
    }

    func changeShortcut(_ action: ShortcutAction) {
        guard status == .idle else { return }
        hotKeys.stopCapture()
        capturing = action
        shortcutError = nil
        hotKeys.capture { [weak self] shortcut in
            guard let self else { return }
            capturing = nil
            if let shortcut { set(shortcut, for: action) } else { registerShortcuts() }
        }
    }

    func cancelShortcutChange() {
        guard capturing != nil else { return }
        hotKeys.stopCapture()
        capturing = nil
        registerShortcuts()
    }

    func resetShortcuts() {
        cancelShortcutChange()
        shortcuts = [.toggle: .defaultToggle, .hold: .defaultHold]
        for action in shortcuts.keys {
            UserDefaults.standard.removeObject(forKey: "shortcut\(action.rawValue)")
        }
        shortcutError = nil
        registerShortcuts()
    }

    private func set(_ shortcut: Shortcut, for action: ShortcutAction) {
        let taken = shortcuts.contains {
            $0.key != action && $0.value.keyCode == shortcut.keyCode
                && $0.value.modifiers == shortcut.modifiers
        }
        if taken {
            shortcutError = "The other action already uses \(shortcut.name)"
        } else {
            shortcuts[action] = shortcut
            let data = try? JSONEncoder().encode(shortcut)
            UserDefaults.standard.set(data, forKey: "shortcut\(action.rawValue)")
        }
        registerShortcuts()
    }

    private func registerShortcuts() {
        if !hotKeys.register(shortcuts) {
            shortcutError = "macOS rejected a shortcut. Choose another one."
        }
    }

    private static func saved(_ action: ShortcutAction) -> Shortcut? {
        guard let data = UserDefaults.standard.data(forKey: "shortcut\(action.rawValue)") else { return nil }
        return try? JSONDecoder().decode(Shortcut.self, from: data)
    }

    func playLastRecording() {
        do {
            try recorder.play()
            isPlaying = true
        } catch {
            errorMessage = "Could not play the recording"
        }
    }

    func stopPlayback() {
        recorder.stopPlayback()
        isPlaying = false
    }

    private func show(_ fraction: Double, _ phase: DownloadPhase) {
        // Late progress updates must not overwrite "ready" or "failed".
        switch modelState {
        case .downloading, .loading: break
        default: return
        }
        if case .downloading = phase {
            modelState = .downloading(fraction)
        } else if case .compiling = phase {
            modelState = .loading
        }
    }

    private func transcribe() async {
        defer { status = .idle }

        let raw: String
        let start = Date()
        do {
            raw = try await transcriber.transcribe(recorder.fileURL)
        } catch {
            errorMessage = "Could not transcribe (very short recordings can fail)"
            return
        }
        transcriptionSeconds = Date().timeIntervalSince(start)

        guard !raw.isEmpty else {
            errorMessage = "No speech detected"
            return
        }

        let text = cleanupEnabled ? await cleanedUp(raw) : raw
        transcript = text
        rawTranscript = cleanupSeconds == nil ? "" : raw

        if !TextInserter.insert(text + " ") {
            errorMessage = "Copied to clipboard. Allow Accessibility access to insert text automatically."
        }
    }

    // Falls back to the raw transcript if cleanup can't run.
    private func cleanedUp(_ raw: String) async -> String {
        guard cleanupState == .ready else {
            errorMessage = "The cleanup model isn't ready, so the raw text was used"
            return raw
        }
        let start = Date()
        do {
            let text = try await cleaner.clean(raw)
            cleanupSeconds = Date().timeIntervalSince(start)
            return text
        } catch {
            errorMessage = "Cleanup failed, so the raw text was used"
            return raw
        }
    }

    private func startRecording(forHold: Bool = false) async {
        // Ignore extra key presses while the permission prompt is open.
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        errorMessage = nil
        guard await AVCaptureDevice.requestAccess(for: .audio) else {
            SoundFeedback.problem()
            errorMessage = "Allow the microphone in System Settings → Privacy & Security → Microphone"
            return
        }
        // The key may have been released while macOS was asking for access.
        if forHold && !holding { return }
        do {
            try recorder.start()
            isPlaying = false
            status = .recording
            SoundFeedback.recordingStarted()
        } catch {
            errorMessage = "Could not start recording"
            SoundFeedback.problem()
        }
    }
}
