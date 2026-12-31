import AVFoundation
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

@MainActor
@Observable
final class AppState {
    private(set) var status: DictationStatus = .idle
    private(set) var hotKeyWorking = false
    private(set) var lastDuration: TimeInterval?
    private(set) var errorMessage: String?

    @ObservationIgnored private var hotKey: HotKey?
    @ObservationIgnored private let recorder = AudioRecorder()
    @ObservationIgnored private var isStarting = false

    init() {
        hotKey = HotKey { [weak self] in self?.toggle() }
        hotKeyWorking = hotKey?.isRegistered ?? false
    }

    func toggle() {
        if recorder.isRecording {
            lastDuration = recorder.stop()
            status = .idle
        } else {
            Task { await startRecording() }
        }
    }

    func playLastRecording() {
        do {
            try recorder.play()
        } catch {
            errorMessage = "Could not play the recording"
        }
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
            status = .recording
        } catch {
            errorMessage = "Could not start recording"
        }
    }
}
