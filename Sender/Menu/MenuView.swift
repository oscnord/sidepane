import SwiftUI

/// One sheet with rows, like Apple's Wi-Fi and Sound menus.
struct MenuView: View {
    let controller: SessionController
    @State private var showsSettings = false

    var body: some View {
        VStack(spacing: 0) {
            MenuHeader(controller: controller)
            if controller.isShowing {
                MenuDivider()
                DisplayControls(controller: controller)
            } else if let problem = controller.problem {
                ProblemRow(problem: problem, isBlocking: true)
            }
            MenuDivider()
            MenuFooter(controller: controller, showsSettings: $showsSettings)
            if showsSettings {
                MenuDivider()
                SettingsRows()
            }
        }
        .frame(width: 300)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in showsSettings = false }
    }
}
