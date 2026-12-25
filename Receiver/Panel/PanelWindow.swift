import AppKit
import Carbon.HIToolbox
import QuartzCore

/// The full-screen window that turns this Mac into a monitor.
@MainActor
final class PanelWindow {
    let layer = CAMetalLayer()
    var onEscape: () -> Void = {}

    private let window = KeyWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    private var isShown = false
    private var hiding: Task<Void, any Error>?

    init(panel: Panel, device: MTLDevice) {
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.displayP3)
        layer.drawableSize = CGSize(width: panel.pixelsWide, height: panel.pixelsHigh)
        layer.isOpaque = true

        let view = NSView()
        view.layer = layer
        view.wantsLayer = true
        window.contentView = view
        window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.canBecomeVisibleWithoutLogin = true
        window.backgroundColor = .black
        window.onEscape = { [weak self] in self?.onEscape() }
        // macOS brings the pointer back when the screen wakes up.
        NSWorkspace.shared.notificationCenter
            .addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.keepPointerHidden() }
            }
    }

    func show() {
        stopHiding()
        guard !isShown, let screen = NSScreen.screens.first else { return }
        isShown = true
        window.setFrame(screen.frame, display: true)
        window.makeKeyAndOrderFront(nil)
        LockScreenSpace.add(window)
        NSApp.activate(ignoringOtherApps: true)
        OwnPointer.hide()
    }

    func hide() {
        stopHiding()
        guard isShown else { return }
        isShown = false
        window.orderOut(nil)
        OwnPointer.show()
        Log.info("picture hidden")
    }

    /// Leaves the last picture up for a moment, because most interruptions are over before that.
    func hideLater() {
        guard hiding == nil else { return }
        hiding = Task {
            try await Task.sleep(for: .seconds(2))
            hide()
        }
    }

    private func keepPointerHidden() {
        if isShown { OwnPointer.hide() }
    }

    private func stopHiding() {
        hiding?.cancel()
        hiding = nil
    }
}

private final class KeyWindow: NSWindow {
    var onEscape: () -> Void = {}

    override var canBecomeKey: Bool { true }

    override func keyDown(with event: NSEvent) {
        if Int(event.keyCode) == kVK_Escape { onEscape() }
    }

    /// Keeps shortcuts like Quit and Hide from reaching the app behind the picture.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        event.modifierFlags.contains(.command) || super.performKeyEquivalent(with: event)
    }
}
