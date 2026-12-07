import ApplicationServices
import Carbon

struct ProtectedShortcutFilter {
    enum Decision: Equatable {
        case passThrough, suppress, capture(CaptureMode)
    }

    var bindings: [(CaptureMode, KeyChord)] = []
    private var heldKeys: Set<UInt32> = []

    func mode(code: UInt32, modifiers: UInt32) -> CaptureMode? {
        bindings.first { $0.1.code == code && $0.1.modifiers == modifiers }?.0
    }

    mutating func handle(code: UInt32, modifiers: UInt32, released: Bool,
                         repeated: Bool, recording: Bool) -> Decision {
        if released { return heldKeys.remove(code) != nil ? .suppress : .passThrough }
        if repeated { return heldKeys.contains(code) ? .suppress : .passThrough }
        heldKeys.remove(code)
        guard !recording, let mode = mode(code: code, modifiers: modifiers) else { return .passThrough }
        heldKeys.insert(code)
        return .capture(mode)
    }

    mutating func reset() { heldKeys.removeAll() }
}

@MainActor
final class ShortcutProtection {
    enum Status {
        case off, needsPermission, unavailable, active
    }

    private(set) var status: Status = .off
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var filter = ProtectedShortcutFilter()
    var recording = false
    var onPress: ((CaptureMode) -> Void)?
    var onInterruption: (() -> Void)?

    func configure(enabled: Bool, bindings: [(CaptureMode, KeyChord)]) {
        filter.bindings = bindings
        guard enabled else {
            stop()
            return
        }
        guard AXIsProcessTrusted() else {
            stop()
            status = .needsPermission
            return
        }
        if let tap, CGEvent.tapIsEnabled(tap: tap) { return }
        stop()
        status = .unavailable
        let events = (CGEventMask(1) << CGEventType.keyDown.rawValue) |
                     (CGEventMask(1) << CGEventType.keyUp.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: events, callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    MainActor.assumeIsolated {
                        let protection = Unmanaged<ShortcutProtection>.fromOpaque(context).takeUnretainedValue()
                        protection.handleInterruption(type)
                    }
                    return nil
                }
                guard let code = UInt32(exactly: event.getIntegerValueField(.keyboardEventKeycode)) else {
                    return Unmanaged.passUnretained(event)
                }
                let flags = event.flags
                let repeated = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
                let suppress = MainActor.assumeIsolated {
                    let protection = Unmanaged<ShortcutProtection>.fromOpaque(context).takeUnretainedValue()
                    return protection.handle(code: code, flags: flags, released: type == .keyUp, repeated: repeated)
                }
                return suppress ? nil : Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return }
        guard let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else {
            CFMachPortInvalidate(tap)
            return
        }
        self.tap = tap
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        status = .active
    }

    func protects(_ mode: CaptureMode) -> Bool {
        guard status == .active, let tap, CGEvent.tapIsEnabled(tap: tap),
              let chord = filter.bindings.first(where: { $0.0 == mode })?.1 else { return false }
        return filter.mode(code: chord.code, modifiers: chord.modifiers) == mode
    }

    func requestPermission() {
        // The SDK imports kAXTrustedCheckOptionPrompt as a mutable C global.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
        filter.reset()
        status = .off
    }

    private func handleInterruption(_ type: CGEventType) {
        filter.reset()
        let trusted = AXIsProcessTrusted()
        if type == .tapDisabledByTimeout, trusted, let tap {
            CGEvent.tapEnable(tap: tap, enable: true)
            if CGEvent.tapIsEnabled(tap: tap) { return }
        }
        status = trusted ? .unavailable : .needsPermission
        Task { [weak self] in self?.onInterruption?() }
    }

    private func handle(code: UInt32, flags: CGEventFlags, released: Bool, repeated: Bool) -> Bool {
        var modifiers: UInt32 = 0
        if flags.contains(.maskControl) { modifiers |= UInt32(controlKey) }
        if flags.contains(.maskAlternate) { modifiers |= UInt32(optionKey) }
        if flags.contains(.maskShift) { modifiers |= UInt32(shiftKey) }
        if flags.contains(.maskCommand) { modifiers |= UInt32(cmdKey) }
        switch filter.handle(code: code, modifiers: modifiers, released: released, repeated: repeated,
                             recording: recording) {
        case .passThrough: return false
        case .suppress: return true
        case .capture(let mode):
            // Return to the event server before starting screenshot work.
            Task { [weak self] in
                guard let self, status == .active, !recording,
                      filter.mode(code: code, modifiers: modifiers) == mode else { return }
                onPress?(mode)
            }
            return true
        }
    }
}
