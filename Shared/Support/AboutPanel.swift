import AppKit

@MainActor
enum AboutPanel {
    static func show() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits, .version: ""])
    }

    private static var credits: NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.paragraphSpacing = 6
        let base: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize), .foregroundColor: NSColor.labelColor, .paragraphStyle: style,
        ]
        let text = NSMutableAttributedString(string: "Turns a 5K iMac into a display for a MacBook.\n", attributes: base)
        let link = base.merging([.link: "https://github.com/oscnord/sidepane"]) { $1 }
        text.append(NSAttributedString(string: "github.com/oscnord/sidepane", attributes: link))
        return text
    }
}
