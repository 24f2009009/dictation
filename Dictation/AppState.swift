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
    @ObservationIgnored private var hotKey: HotKey?

    init() {
        hotKey = HotKey { [weak self] in self?.toggle() }
        hotKeyWorking = hotKey?.isRegistered ?? false
    }

    // Step 1 only flips the status. Recording is added in step 2.
    func toggle() {
        status = status == .idle ? .recording : .idle
    }
}
