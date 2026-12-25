import SwiftUI

@main
@MainActor
enum Launcher {
    private static let delegate = AppDelegate()

    static func main() {
        guard LoginScreen.isActive else { return ReceiverApp.main() }
        NSApplication.shared.delegate = delegate
        NSApplication.shared.run()
    }
}

private struct ReceiverApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            DisplayMenu(peer: delegate.peer)
        } label: {
            Image(nsImage: .panes(isShowing: delegate.peer != nil))
        }
        .menuBarExtraStyle(.window)
    }
}
