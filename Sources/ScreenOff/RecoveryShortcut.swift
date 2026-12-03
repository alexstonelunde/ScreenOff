import AppKit
import Carbon.HIToolbox
import CoreGraphics

@MainActor
final class RecoveryShortcut: ObservableObject {
    @Published private(set) var isListening = false
    private let recover: () -> Void
    private var sequence = CommandTapSequence()
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    init(recover: @escaping () -> Void) {
        self.recover = recover
    }

    func refresh() {
        guard CGPreflightListenEventAccess() else {
            stop()
            return
        }
        if let tap, CFMachPortIsValid(tap), CGEvent.tapIsEnabled(tap: tap) { return }
        stop()
        let mask = (CGEventMask(1) << CGEventType.flagsChanged.rawValue)
            | (CGEventMask(1) << CGEventType.keyDown.rawValue)
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                         options: .listenOnly, eventsOfInterest: mask,
                                         callback: recoveryTapCallback,
                                         userInfo: Unmanaged.passUnretained(self).toOpaque()),
              let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else { return }
        self.tap = tap
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        isListening = true
    }

    func requestPermission() {
        if !CGPreflightListenEventAccess() { _ = CGRequestListenEventAccess() }
        refresh()
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        source = nil
        sequence.reset()
        if isListening { isListening = false }
    }

    fileprivate func receive(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            sequence.reset()
            // Recheck authorisation outside the event tap callback.
            Task { @MainActor [weak self] in
                guard let self, self.tap != nil else { return }
                self.refresh()
            }
            return
        }
        guard type == .flagsChanged,
              [Int64(kVK_Command), Int64(kVK_RightCommand)].contains(event.getIntegerValueField(.keyboardEventKeycode)),
              event.flags.intersection([.maskShift, .maskControl, .maskAlternate, .maskSecondaryFn]).isEmpty else {
            // A key down interrupts the gesture. Its key code and text are unused.
            sequence.reset()
            return
        }
        if sequence.update(commandDown: event.flags.contains(.maskCommand),
                           at: Double(event.timestamp) / 1_000_000_000) {
            Task { @MainActor [weak self] in self?.recover() }
        }
    }
}

private let recoveryTapCallback: CGEventTapCallBack = { _, type, event, context in
    if let context {
        let shortcut = Unmanaged<RecoveryShortcut>.fromOpaque(context).takeUnretainedValue()
        MainActor.assumeIsolated { shortcut.receive(type, event) }
    }
    return Unmanaged.passUnretained(event)
}
