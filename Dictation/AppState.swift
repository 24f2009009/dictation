import AVFoundation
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
    private(set) var hotKeyWorking = false
    private(set) var lastDuration: TimeInterval?
    private(set) var errorMessage: String?
    private(set) var isPlaying = false
    private(set) var modelState: ModelState = .notDownloaded
    private(set) var transcript = ""
    private(set) var transcriptionSeconds: Double?

    @ObservationIgnored private var hotKey: HotKey?
    @ObservationIgnored private let recorder = AudioRecorder()
    @ObservationIgnored private var isStarting = false
    @ObservationIgnored private let transcriber = Transcriber()

    init() {
        hotKey = HotKey { [weak self] in self?.toggle() }
        hotKeyWorking = hotKey?.isRegistered ?? false
        TextInserter.requestAccess()
        recorder.onPlaybackFinished = { [weak self] in self?.isPlaying = false }
        // Already downloaded on an earlier run: load it right away.
        if Transcriber.isModelDownloaded() { prepareModel() }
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

    func toggle() {
        // Ignore the hotkey while the last recording is being transcribed.
        guard status != .processing else { return }

        if recorder.isRecording {
            lastDuration = recorder.stop()
            transcript = ""
            transcriptionSeconds = nil
            if modelState == .ready {
                status = .processing
                Task { await transcribe() }
            } else {
                status = .idle
                errorMessage = "The speech model isn't ready, so there is no transcript"
            }
        } else {
            Task { await startRecording() }
        }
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
        let start = Date()
        do {
            transcript = try await transcriber.transcribe(recorder.fileURL)
            transcriptionSeconds = Date().timeIntervalSince(start)
            if transcript.isEmpty {
                errorMessage = "No speech detected"
            } else if !TextInserter.insert(transcript + " ") {
                errorMessage = "Copied to clipboard. Allow Accessibility access to insert text automatically."
            }
        } catch {
            errorMessage = "Could not transcribe (very short recordings can fail)"
        }
        status = .idle
    }

    private func startRecording() async {
        // Ignore extra key presses while the permission prompt is open.
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        errorMessage = nil
        guard await AVCaptureDevice.requestAccess(for: .audio) else {
            errorMessage = "Allow the microphone in System Settings → Privacy & Security → Microphone"
            return
        }
        do {
            try recorder.start()
            isPlaying = false
            status = .recording
        } catch {
            errorMessage = "Could not start recording"
        }
    }
}
