import AppKit
import Carbon.HIToolbox

// Watches for both shortcuts in every app, and captures new ones.
@MainActor
final class HotKeyManager {
    var onPress: (ShortcutAction) -> Void = { _ in }
    var onRelease: (ShortcutAction) -> Void = { _ in }
    var onCancelHold: () -> Void = {}

    private var shortcuts: [ShortcutAction: Shortcut] = [:]
    private var refs: [EventHotKeyRef] = []
    private var handlerRef: EventHandlerRef?
    private var monitors: [Any] = []
    private var captureMonitor: Any?
    private var singleKeyDown: ShortcutAction?

    init() {
        installComboHandler()
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        let global = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            let (type, code, flags) = (event.type, event.keyCode, event.modifierFlags.rawValue)
            MainActor.assumeIsolated { self?.handle(type, code, flags) }
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            let (type, code, flags) = (event.type, event.keyCode, event.modifierFlags.rawValue)
            MainActor.assumeIsolated { self?.handle(type, code, flags) }
            return event
        }
        monitors = [global, local].compactMap { $0 }
    }

    // Returns false if macOS rejects one of the combinations.
    func register(_ newShortcuts: [ShortcutAction: Shortcut]) -> Bool {
        unregister()
        shortcuts = newShortcuts
        var success = true
        for (action, shortcut) in newShortcuts where !shortcut.isSingleKey {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: OSType(0x44435441), id: action.rawValue)
            let result = RegisterEventHotKey(UInt32(shortcut.keyCode), shortcut.modifiers, id,
                                             GetApplicationEventTarget(), 0, &ref)
            if result == noErr, let ref { refs.append(ref) } else { success = false }
        }
        return success
    }

    private func unregister() {
        refs.forEach { _ = UnregisterEventHotKey($0) }
        refs = []
        shortcuts = [:]
        singleKeyDown = nil
    }

    // Waits for the next shortcut typed in the app window. Escape gives nil.
    func capture(completion: @escaping (Shortcut?) -> Void) {
        unregister()
        var candidate: UInt16?
        captureMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
            MainActor.assumeIsolated {
                var result: Shortcut?
                if event.type == .keyDown {
                    candidate = nil
                    result = Shortcut.combination(from: event)
                    if result == nil && event.keyCode != UInt16(kVK_Escape) { return }
                } else if let key = Shortcut.singleKeys[event.keyCode] {
                    if event.modifierFlags.rawValue & key.mask != 0 {
                        candidate = event.keyCode
                        return
                    }
                    guard candidate == event.keyCode else { return }
                    result = Shortcut(keyCode: event.keyCode, isSingleKey: true, name: key.name)
                } else {
                    return
                }
                self?.stopCapture()
                completion(result)
            }
            return nil
        }
    }

    func stopCapture() {
        if let captureMonitor { NSEvent.removeMonitor(captureMonitor) }
        captureMonitor = nil
    }

    // Single-key shortcuts.
    private func handle(_ type: NSEvent.EventType, _ code: UInt16, _ flags: UInt) {
        let match = shortcuts.first { $0.value.isSingleKey && $0.value.keyCode == code }
        if type == .flagsChanged, let match, let key = Shortcut.singleKeys[code] {
            if flags & key.mask != 0 {
                singleKeyDown = match.key
                if match.key == .hold { onPress(.hold) }
            } else if singleKeyDown == match.key {
                singleKeyDown = nil
                // A toggle key fires on release, so it can still be used in combinations.
                if match.key == .hold { onRelease(.hold) } else { onPress(.toggle) }
            }
        } else if singleKeyDown != nil {
            // Another key was pressed, so this was normal typing.
            if singleKeyDown == .hold { onCancelHold() }
            singleKeyDown = nil
        }
    }

    // Combination shortcuts.
    private func installComboHandler() {
        var types = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject),
                              EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            let number = id.id
            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated {
                guard let action = ShortcutAction(rawValue: number) else { return }
                if pressed { manager.onPress(action) } else { manager.onRelease(action) }
            }
            return noErr
        }, 2, &types, Unmanaged.passUnretained(self).toOpaque(), &handlerRef)
    }
}
