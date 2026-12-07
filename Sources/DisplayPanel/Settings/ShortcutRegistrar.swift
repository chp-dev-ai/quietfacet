import AppKit
import Carbon

struct ShortcutPressGate {
    private var held: Set<UInt32> = []
    var hasHeldKeys: Bool { !held.isEmpty }

    mutating func deliver(_ id: UInt32, released: Bool, recording: Bool) -> Bool {
        if released {
            held.remove(id)
            return false
        }
        return held.insert(id).inserted && !recording
    }

    mutating func reconcileHeldKeys(_ isKeyDown: (UInt32) -> Bool) {
        held = held.filter(isKeyDown)
    }

    mutating func remove(_ id: UInt32) { held.remove(id) }
    mutating func reset() { held.removeAll() }
}

@MainActor
final class ShortcutRegistrar {
    private struct Binding {
        let chord: KeyChord
        let ref: EventHotKeyRef
        let id: UInt32
    }

    private var bindings: [CaptureMode: Binding] = [:]
    private var pressed = ShortcutPressGate()
    private var releaseCheck: Task<Void, Never>?
    private var nextID: UInt32 = 1
    private var handler: EventHandlerRef?
    let protection = ShortcutProtection()
    var recording = false {
        didSet { protection.recording = recording }
    }
    var onPress: ((CaptureMode) -> Void)?

    func configureProtection(enabled: Bool, chords: [CaptureMode: KeyChord]) {
        // Prefer registered owners if older preferences contain duplicate bindings.
        let modes = CaptureMode.allCases
        let orderedModes = modes.filter { bindings[$0] != nil } + modes.filter { bindings[$0] == nil }
        protection.onPress = { [weak self] mode in self?.onPress?(mode) }
        protection.configure(enabled: enabled, bindings: orderedModes.compactMap { mode in
            chords[mode].map { (mode, $0) }
        })
    }

    func install() -> OSStatus {
        guard handler == nil else { return noErr }
        var events = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        return InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                  id.signature == 0x5146_4354 else { return OSStatus(eventNotHandledErr) }
            let released = GetEventKind(event) == kEventHotKeyReleased
            return MainActor.assumeIsolated {
                let driver = Unmanaged<ShortcutRegistrar>.fromOpaque(context).takeUnretainedValue()
                driver.receive(id.id, released: released)
                return noErr
            }
        }, events.count, &events, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func replace(_ mode: CaptureMode, with chord: KeyChord?) throws {
        let previous = bindings[mode]
        if let chord {
            if previous?.chord.code == chord.code, previous?.chord.modifiers == chord.modifiers { return }
            guard !bindings.contains(where: {
                $0.key != mode && $0.value.chord.code == chord.code && $0.value.chord.modifiers == chord.modifiers
            }) else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(eventHotKeyExistsErr)) }
            let status = install()
            guard status == noErr else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
            let id = nextID
            nextID &+= 1
            var ref: EventHotKeyRef?
            let result = RegisterEventHotKey(chord.code, chord.modifiers,
                                             EventHotKeyID(signature: 0x5146_4354, id: id),
                                             GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &ref)
            guard result == noErr, let ref else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(result)) }
            bindings[mode] = Binding(chord: chord, ref: ref, id: id)
        } else {
            bindings.removeValue(forKey: mode)
        }
        if let previous {
            UnregisterEventHotKey(previous.ref)
            pressed.remove(previous.id)
        }
    }

    func stop() {
        protection.stop()
        for binding in bindings.values { UnregisterEventHotKey(binding.ref) }
        bindings.removeAll()
        pressed.reset()
        releaseCheck?.cancel()
        releaseCheck = nil
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }

    private func receive(_ id: UInt32, released: Bool) {
        guard let mode = bindings.first(where: { $0.value.id == id })?.key else { return }
        let shouldDeliver = pressed.deliver(id, released: released, recording: recording)
        checkForMissingReleases()
        if shouldDeliver { onPress?(mode) }
    }

    private func checkForMissingReleases() {
        guard pressed.hasHeldKeys else {
            releaseCheck?.cancel()
            releaseCheck = nil
            return
        }
        guard releaseCheck == nil else { return }
        // A missed Carbon release must not leave the binding held indefinitely.
        releaseCheck = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
                guard let self else { return }
                let bindings = self.bindings
                self.pressed.reconcileHeldKeys { id in
                    guard let binding = bindings.values.first(where: { $0.id == id }),
                          let key = CGKeyCode(exactly: binding.chord.code) else { return false }
                    return CGEventSource.keyState(.combinedSessionState, key: key)
                }
                if !self.pressed.hasHeldKeys {
                    self.releaseCheck = nil
                    return
                }
            }
        }
    }
}

final class ShortcutInput: NSView {
    private let receive: (KeyChord) -> Void
    var didEnd: (() -> Void)?

    init(receive: @escaping (KeyChord) -> Void) {
        self.receive = receive
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override var acceptsFirstResponder: Bool { true }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        didEnd?()
        return true
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        window?.firstResponder === self && record(event)
    }

    override func keyDown(with event: NSEvent) {
        if !record(event) { super.keyDown(with: event) }
    }

    private func record(_ event: NSEvent) -> Bool {
        if event.keyCode == UInt16(kVK_Escape) {
            didEnd?()
            return true
        }
        if event.keyCode == UInt16(kVK_Tab), event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            return false
        }
        let flags = event.modifierFlags
        guard flags.contains(.control) || flags.contains(.command) || flags.contains(.option),
              let key = event.charactersIgnoringModifiers?.uppercased(),
              key.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }), !key.isEmpty else {
            NSSound.beep()
            return true
        }
        var bits = 0
        if flags.contains(.control) { bits |= controlKey }
        if flags.contains(.option) { bits |= optionKey }
        if flags.contains(.shift) { bits |= shiftKey }
        if flags.contains(.command) { bits |= cmdKey }
        receive(KeyChord(code: UInt32(event.keyCode), modifiers: UInt32(bits), key: key))
        return true
    }
}
