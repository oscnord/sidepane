import SwiftUI

/// Made anew each time it unfolds, so it always starts from the current state.
struct SettingsRows: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            MenuDivider().padding(.bottom, 5)
            OpenAtLoginRow()
            DebugLogRow()
            ActionRow(title: "Display Settings…") { openURL(Self.displaySettings) }
            if !BrightnessKeys.isAllowed {
                ActionRow(title: "Allow brightness keys…") { BrightnessKeys.requestAccess() }
            }
            MenuDivider().padding(.vertical, 5)
            AboutAndQuitRows()
        }
        .padding(.bottom, 8)
    }

    private static let displaySettings = URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension")!
}
