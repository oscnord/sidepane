import SwiftUI

/// Made anew each time it unfolds, so it always starts from the current state.
struct SettingsRows: View {
    var body: some View {
        VStack(spacing: 0) {
            MenuDivider().padding(.bottom, 5)
            OpenAtLoginRow()
            DebugLogRow()
            if !BrightnessKeys.isAllowed {
                ActionRow(title: "Allow brightness keys…") { BrightnessKeys.requestAccess() }
            }
            MenuDivider().padding(.vertical, 5)
            AboutAndQuitRows()
        }
        .padding(.bottom, 8)
    }
}
