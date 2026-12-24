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
            if !LoginScreen.isActive {
                let menu = StatusMenu()
                server.onPeerChange = { menu.peer = $0 }
                self.menu = menu
                CameraCapture.requestAccess()
            }
            try server.start()
            self.server = server
        } catch {
            Log.session.error("can't start: \(String(describing: error))")
            NSApp.terminate(nil)
        }
    }
}
