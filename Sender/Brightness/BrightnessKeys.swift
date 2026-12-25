import AppKit

/// Sends the brightness keys to the iMac while the pointer is on it.
@MainActor
final class BrightnessKeys {
    static var isAllowed: Bool { AXIsProcessTrusted() }

    static func requestAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    var isActive: () -> Bool = { false }
    var onStep: (Float) -> Void = { _ in }

    private var tap: CFMachPort?

    func start() {
        guard tap == nil, Self.isAllowed else { return }
        let types: [CGEventType] = [.keyDown, .keyUp, .systemDefined]
        let mask = types.reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, context in
                nonisolated(unsafe) let event = event
                let isHandled = onMain(context) { (keys: BrightnessKeys) in keys.handle(event, type: type) }
                return isHandled ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
        guard let tap else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    }

    private func handle(_ event: CGEvent, type: CGEventType) -> Bool {
        if type == .tapDisabledByTimeout, let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        guard let press = BrightnessPress(event, type: type), isActive() else { return false }
        let step = stepSize(for: event)
        if press.isDown { onStep(press.isUp ? step : -step) }
        return true
    }

    /// Shift and Option take quarter steps, as they do on a MacBook.
    private func stepSize(for event: CGEvent) -> Float {
        event.flags.isSuperset(of: [.maskShift, .maskAlternate]) ? 1.0 / 64 : 1.0 / 16
    }
}

private extension CGEventType {
    static let systemDefined = CGEventType(rawValue: UInt32(NX_SYSDEFINED))!
}

/// A brightness key press, which arrives as a media key or as a plain key depending on the keyboard.
private struct BrightnessPress {
    let isUp: Bool
    let isDown: Bool

    init?(_ event: CGEvent, type: CGEventType) {
        switch type {
        case .systemDefined: self.init(mediaKey: event)
        case .keyDown, .keyUp: self.init(key: event, isDown: type == .keyDown)
        default: return nil
        }
    }

    private init?(mediaKey event: CGEvent) {
        guard let event = NSEvent(cgEvent: event), event.subtype.rawValue == NX_SUBTYPE_AUX_CONTROL_BUTTONS else { return nil }
        let key = Int32(event.data1 >> 16)
        guard key == NX_KEYTYPE_BRIGHTNESS_UP || key == NX_KEYTYPE_BRIGHTNESS_DOWN else { return nil }
        isUp = key == NX_KEYTYPE_BRIGHTNESS_UP
        isDown = (event.data1 >> 8) & 0xFF == NX_KEYDOWN
    }

    private init?(key event: CGEvent, isDown: Bool) {
        let up = 144, down = 145
        let key = Int(event.getIntegerValueField(.keyboardEventKeycode))
        guard key == up || key == down else { return nil }
        isUp = key == up
        self.isDown = isDown
    }
}
