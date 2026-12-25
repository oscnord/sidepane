import SwiftUI

extension ShapeStyle where Self == Color {
    /// The system's secondary colour is too faint on glass.
    static var quiet: Color { .primary.opacity(0.9) }
}

struct MenuDivider: View {
    var body: some View {
        Divider().padding(.horizontal, 16)
    }
}
