import AppKit
import Carbon.HIToolbox

enum ShortcutAction: UInt32 {
    case toggle = 1, hold = 2
}

// Either a combination (Option+Space) or a single modifier key (Right Option).
struct Shortcut: Codable, Equatable {
    var keyCode: UInt16
    var modifiers: UInt32 = 0
    var isSingleKey = false
    var name: String

    static let defaultToggle = Shortcut(keyCode: UInt16(kVK_Space),
                                        modifiers: UInt32(optionKey), name: "⌥ Space")
    static let defaultHold = Shortcut(keyCode: 61, isSingleKey: true, name: "Right Option")

    // Modifier key codes, with the flag bit that shows each one is down.
    static let singleKeys: [UInt16: (name: String, mask: UInt)] = [
        54: ("Right Command", 0x10), 55: ("Left Command", 0x8),
        56: ("Left Shift", 0x2), 60: ("Right Shift", 0x4),
        58: ("Left Option", 0x20), 61: ("Right Option", 0x40),
        59: ("Left Control", 0x1), 62: ("Right Control", 0x2000),
        63: ("Fn", 0x800000)
    ]

    // Returns nil for plain keys, which would block normal typing.
    static func combination(from event: NSEvent) -> Shortcut? {
        let flags = event.modifierFlags
        var modifiers = 0
        var name = ""
        if flags.contains(.control) { modifiers |= controlKey; name += "⌃" }
        if flags.contains(.option) { modifiers |= optionKey; name += "⌥" }
        if flags.contains(.shift) { modifiers |= shiftKey; name += "⇧" }
        if flags.contains(.command) { modifiers |= cmdKey; name += "⌘" }
        guard modifiers & (controlKey | optionKey | cmdKey) != 0 else { return nil }

        let special: [UInt16: String] = [49: "Space", 36: "Return", 48: "Tab", 51: "Delete"]
        let key = special[event.keyCode]
            ?? event.charactersIgnoringModifiers?.uppercased() ?? "Key \(event.keyCode)"
        return Shortcut(keyCode: event.keyCode, modifiers: UInt32(modifiers),
                        name: name + " " + key)
    }
}
