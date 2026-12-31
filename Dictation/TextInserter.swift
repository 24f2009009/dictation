import AppKit
import Carbon.HIToolbox

// Puts text at the cursor of the frontmost app by pasting it.
@MainActor
enum TextInserter {
    // Shows the macOS Accessibility prompt if access is missing.
    @discardableResult
    static func requestAccess() -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    // Returns false if it could only copy the text to the clipboard.
    static func insert(_ text: String) -> Bool {
        let pasteboard = NSPasteboard.general

        guard AXIsProcessTrusted() else {
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            return false
        }

        // Remember what was on the clipboard so it can be put back.
        let saved = (pasteboard.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) {
                    copy.setData(data, forType: type)
                }
            }
            return copy
        }

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        let ourChange = pasteboard.changeCount
        pressCommandV()

        Task {
            try? await Task.sleep(for: .milliseconds(500))
            // Don't overwrite anything copied in the meantime.
            guard pasteboard.changeCount == ourChange else { return }
            pasteboard.clearContents()
            pasteboard.writeObjects(saved)
        }
        return true
    }

    private static func pressCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source,
                                virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: isDown)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }
}
