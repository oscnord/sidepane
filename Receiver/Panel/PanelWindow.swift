import AppKit
import QuartzCore

/// The full-screen window that turns this Mac into a monitor.
@MainActor
final class PanelWindow {
    let layer = CAMetalLayer()
    var onEscape: () -> Void = {}

    private let window = KeyWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    private var isShown = false

    init(panel: Panel, device: MTLDevice) {
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.displayP3)
        layer.drawableSize = CGSize(width: panel.pixelsWide, height: panel.pixelsHigh)
        layer.displaySyncEnabled = false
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
    }

    func show() {
        guard !isShown, let screen = NSScreen.screens.first else { return }
        isShown = true
        window.setFrame(screen.frame, display: true)
        window.makeKeyAndOrderFront(nil)
        LockScreenSpace.add(window)
        NSApp.activate(ignoringOtherApps: true)
        OwnPointer.hide()
    }

    func hide() {
        guard isShown else { return }
        isShown = false
        window.orderOut(nil)
        OwnPointer.show()
    }
}

private final class KeyWindow: NSWindow {
    var onEscape: () -> Void = {}

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onEscape()
    }

    override func keyDown(with event: NSEvent) {
        interpretKeyEvents([event])
    }

    override func insertText(_ insertString: Any) {}

    override func doCommand(by selector: Selector) {
        guard selector == #selector(cancelOperation) else { return }
        cancelOperation(nil)
    }
}
