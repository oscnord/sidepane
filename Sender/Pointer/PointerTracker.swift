import AppKit

/// Follows the pointer while it is on the extra display. The picture itself never contains it.
@MainActor
final class PointerTracker {
    private let display: VirtualDisplay
    private let control: ControlChannel
    private var monitors: [Any] = []
    private var timer: Timer?
    private var lastPixel: CGPoint?
    private var lastShape: Int32?
    private var shake = PointerShake()
    private var magnification: CGFloat = 1

    static var location: CGPoint? { CGEvent(source: nil)?.location }

    init(display: VirtualDisplay, control: ControlChannel) {
        self.display = display
        self.control = control
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: moves) { [weak self] _ in self?.updatePosition() },
            NSEvent.addLocalMonitorForEvents(matching: moves) { [weak self] event in
                self?.updatePosition()
                return event
            },
        ].compactMap { $0 }
        // The shape and visibility also change without the pointer moving.
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateAll() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    isolated deinit {
        monitors.forEach(NSEvent.removeMonitor)
        timer?.invalidate()
    }

    private func updateAll() {
        updatePosition()
        updateShape()
    }

    private func updatePosition() {
        let pixel = SystemCursor.isVisible ? Self.location.flatMap(display.pixel(at:)) : nil
        guard pixel != lastPixel else { return }
        lastPixel = pixel
        if let pixel, NSEvent.pressedMouseButtons == 0 { shake.move(to: pixel.x) }
        control.movePointer(to: pixel)
    }

    private func updateShape() {
        let shape = SystemCursor.shape, magnification = nextMagnification
        guard shape != lastShape || shape == nil || magnification != self.magnification, let cursor = NSCursor.currentSystem,
              let image = PointerImage(cursor, scale: display.pixelsPerPoint * magnification) else { return }
        lastShape = shape
        self.magnification = magnification
        control.setPointerImage(image)
    }

    /// Grows and shrinks in a few steps.
    private var nextMagnification: CGFloat {
        let target: CGFloat = shake.isActive ? 4 : 1
        let next = magnification + (target - magnification) * 0.4
        return abs(target - next) < 0.1 ? target : next
    }
}

private enum SystemCursor {
    private static let visible = privateSymbol(
        "SLCursorIsVisible", in: "SkyLight", as: (@convention(c) () -> Bool).self
    )
    private static let seed = privateSymbol(
        "SLSCurrentCursorSeed", in: "SkyLight", as: (@convention(c) () -> Int32).self
    )

    static var isVisible: Bool { visible?() ?? true }

    /// Changes whenever the cursor's image does.
    static var shape: Int32? { seed?() }
}
