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
        control.movePointer(to: pixel)
    }

    private func updateShape() {
        let shape = SystemCursor.shape
        guard shape != lastShape || shape == nil, let cursor = NSCursor.currentSystem,
              let image = PointerImage(cursor, scale: display.pixelsPerPoint) else { return }
        lastShape = shape
        control.setPointerImage(image)
    }
}

private enum SystemCursor {
    private static let visible = privateSymbol(
        "SLSCursorIsVisible", in: "SkyLight", as: (@convention(c) () -> Bool).self
    )
    private static let seed = privateSymbol(
        "SLSCurrentCursorSeed", in: "SkyLight", as: (@convention(c) () -> Int32).self
    )

    static var isVisible: Bool { visible?() ?? true }

    /// Changes whenever the cursor's image does.
    static var shape: Int32? { seed?() }
}
