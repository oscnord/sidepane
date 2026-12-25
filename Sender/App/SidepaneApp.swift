import SwiftUI

@main
struct SidepaneApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuView(controller: delegate.controller)
        } label: {
            Image(nsImage: .panes(isShowing: delegate.controller.isShowing, hasProblem: delegate.controller.problem != nil))
        }
        .menuBarExtraStyle(.window)
    }
}
