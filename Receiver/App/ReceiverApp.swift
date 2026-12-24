import AppKit

@main
@MainActor
enum ReceiverApp {
    private static let delegate = AppDelegate()

    static func main() {
        NSApplication.shared.delegate = delegate
        NSApplication.shared.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var server: DisplayServer?
    private var menu: StatusMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let server = try DisplayServer()
            let menu = StatusMenu()
            server.onPeerChange = { menu.peer = $0 }
            try server.start()
            self.server = server
            self.menu = menu
        } catch {
            Log.session.error("can't start: \(String(describing: error))")
            NSApp.terminate(nil)
        }
    }
}
