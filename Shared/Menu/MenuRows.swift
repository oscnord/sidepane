import SwiftUI

/// The label fills the row, so the switches line up on the right.
struct RowToggle: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) { Text(title).frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(.switch)
            .controlSize(.mini)
    }
}

struct SettingRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        RowToggle(title: title, isOn: $isOn).padding(.horizontal, 16).frame(height: 28)
    }
}

/// Highlights under the pointer, like a menu item.
struct ActionRow: View {
    let title: String
    var shortcut = ""
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                Text(shortcut).foregroundStyle(.primary.opacity(0.5)).accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(.primary.opacity(isHovered ? 0.12 : 0), in: .rect(cornerRadius: 8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .onHover { isHovered = $0 }
    }
}
