import AppKit
import SwiftUI

extension NSImage {
    /// The two panes of the app icon, for the menu bar. The right one is an outline while no picture is showing.
    static func panes(isShowing: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            fill(pane(isLeft: true, in: CGRect(x: 1.4, y: 0.8, width: 7, height: 12)))
            let right = CGRect(x: 9.8, y: 5.2, width: 7, height: 12)
            isShowing ? fill(pane(isLeft: false, in: right)) : outline(pane(isLeft: false, in: right.insetBy(dx: 0.7, dy: 0.7)))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Sidepane"
        return image
    }

    private static func pane(isLeft: Bool, in frame: CGRect) -> NSBezierPath {
        let outer = 4.8, inner = 1.3
        let corners = RectangleCornerRadii(
            topLeading: isLeft ? outer : inner, bottomLeading: isLeft ? outer : inner,
            bottomTrailing: isLeft ? inner : outer, topTrailing: isLeft ? inner : outer
        )
        return NSBezierPath(cgPath: UnevenRoundedRectangle(cornerRadii: corners, style: .continuous).path(in: frame).cgPath)
    }

    private static func fill(_ path: NSBezierPath) {
        NSColor.black.setFill()
        path.fill()
    }

    private static func outline(_ path: NSBezierPath) {
        NSColor.black.setStroke()
        path.lineWidth = 1.4
        path.stroke()
    }
}
