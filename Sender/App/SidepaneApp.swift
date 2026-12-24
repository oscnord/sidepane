import SwiftUI

@main
struct SidepaneApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var controller: SessionController

    init() {
        let controller = SessionController()
        controller.start()
        _controller = State(initialValue: controller)
        delegate.controller = controller
    }

    var body: some Scene {
        MenuBarExtra {
            MenuView(controller: controller)
        } label: {
            Image(systemName: controller.isShowing ? "display.2" : "display")
        }
        .menuBarExtraStyle(.window)
    }
}
