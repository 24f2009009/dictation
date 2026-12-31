import AVFoundation

// Records the microphone to a WAV file and plays it back.
@MainActor
final class AudioRecorder: NSObject, AVAudioPlayerDelegate {
    enum RecordingError: Error { case couldNotStart }

    // Each new recording overwrites the previous one.
    let fileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("last-recording.wav")

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?

    // Called when playback reaches the end on its own.
    var onPlaybackFinished: (() -> Void)?

    var isRecording: Bool { recorder != nil }

    func start() throws {
        stopPlayback()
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
        player?.delegate = self
        player?.play()
    }

    func stopPlayback() {
        player?.stop()
        player = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.onPlaybackFinished?() }
    }
}
