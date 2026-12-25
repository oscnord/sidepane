import AppKit
import SwiftUI

/// One of the two panes of the app icon, placed in a square of any size.
struct Pane: Shape {
    let isLeft: Bool
    var inset = 0.0

    func path(in square: CGRect) -> Path {
        let frame = isLeft ? CGRect(x: 1.4, y: 0.8, width: 7, height: 12) : CGRect(x: 9.8, y: 5.2, width: 7, height: 12)
        let outer = 4.8, inner = 1.3
        let corners = RectangleCornerRadii(
            topLeading: isLeft ? outer : inner, bottomLeading: isLeft ? outer : inner,
            bottomTrailing: isLeft ? inner : outer, topTrailing: isLeft ? inner : outer
        )
        return UnevenRoundedRectangle(cornerRadii: corners, style: .continuous)
            .path(in: frame.insetBy(dx: inset, dy: inset))
            .applying(CGAffineTransform(scaleX: square.width / 18, y: square.height / 18))
    }
}

extension NSImage {
    /// The two panes for the menu bar. The right one is an outline while no picture is showing,
    /// and an exclamation mark when the user has to do something.
    static func panes(isShowing: Bool, hasProblem: Bool = false) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { square in
            fill(Pane(isLeft: true).path(in: square))
            if hasProblem {
                fill(exclamationMark)
            } else if isShowing {
                fill(Pane(isLeft: false).path(in: square))
            } else {
                outline(Pane(isLeft: false, inset: 0.7).path(in: square))
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = hasProblem ? "Sidepane needs attention" : "Sidepane"
        return image
    }

    /// As tall as the pane it stands in for.
    private static var exclamationMark: Path {
        var mark = Path(roundedRect: CGRect(x: 11.1, y: 5.2, width: 3, height: 8), cornerRadius: 1.5)
        mark.addEllipse(in: CGRect(x: 11, y: 14, width: 3.2, height: 3.2))
        return mark
    }

    private static func fill(_ path: Path) {
        NSColor.black.setFill()
        NSBezierPath(cgPath: path.cgPath).fill()
    }

    private static func outline(_ path: Path) {
        NSColor.black.setStroke()
        let line = NSBezierPath(cgPath: path.cgPath)
        line.lineWidth = 1.4
        line.stroke()
    }
}
