import AppKit

// Short macOS system sounds that confirm what the app is doing.
@MainActor
enum SoundFeedback {
    static func recordingStarted() { play("Tink") }
    static func recordingStopped() { play("Pop") }
    static func problem() { play("Basso") }

    private static func play(_ name: String) {
        NSSound(named: name)?.play()
    }
}
