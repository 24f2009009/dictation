import AVFoundation

// Records the microphone to a WAV file and plays it back.
@MainActor
final class AudioRecorder {
    enum RecordingError: Error { case couldNotStart }

    // Each new recording overwrites the previous one.
    let fileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("last-recording.wav")

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?

    var isRecording: Bool { recorder != nil }

    func start() throws {
        player?.stop()
        // 16 kHz mono is what Parakeet expects.
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false
        ]
        let newRecorder = try AVAudioRecorder(url: fileURL, settings: settings)
        guard newRecorder.record() else { throw RecordingError.couldNotStart }
        recorder = newRecorder
    }

    // Returns the length of the recording in seconds.
    func stop() -> TimeInterval {
        let duration = recorder?.currentTime ?? 0
        recorder?.stop()
        recorder = nil
        return duration
    }

    func play() throws {
        player = try AVAudioPlayer(contentsOf: fileURL)
        player?.play()
    }
}
