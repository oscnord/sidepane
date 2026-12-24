import SwiftUI

@main
struct SidepaneApp: App {
    @State private var controller: SessionController

    init() {
        let controller = SessionController()
        controller.start()
        _controller = State(initialValue: controller)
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
