import SwiftUI

/// Shows the iMac's brightness for a moment, as macOS does for its own displays.
@MainActor
final class BrightnessIndicator {
    private static let size = CGSize(width: 240, height: 48)

    private let panel = NSPanel(
        contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
    )
    private var fade: Task<Void, any Error>?

    init() {
        panel.level = .screenSaver
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    }

    func show(_ value: Float, on display: CGDirectDisplayID) {
        guard let area = NSScreen.with(id: display)?.visibleFrame else { return }
        panel.contentView = NSHostingView(rootView: BrightnessLevel(value: value).frame(width: Self.size.width, height: Self.size.height))
        panel.setFrameOrigin(CGPoint(x: area.maxX - Self.size.width - 12, y: area.maxY - Self.size.height - 12))
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        fade?.cancel()
        fade = Task {
            try await Task.sleep(for: .seconds(1.2))
            await NSAnimationContext.runAnimationGroup { [panel] _ in panel.animator().alphaValue = 0 }
            try Task.checkCancellation()
            panel.orderOut(nil)
        }
    }
}

private struct BrightnessLevel: View {
    let value: Float

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "sun.max.fill")
            ProgressView(value: value).tint(.primary)
        }
        .padding(.horizontal, 16)
        .frame(maxHeight: .infinity)
        .background(.regularMaterial, in: .capsule)
    }
}

private extension NSScreen {
    static func with(id: CGDirectDisplayID) -> NSScreen? {
        screens.first { $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID == id }
    }
}
