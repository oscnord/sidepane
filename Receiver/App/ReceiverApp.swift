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
        Log.started()
        do {
            let server = try DisplayServer()
            if !LoginScreen.isActive {
                let menu = StatusMenu()
                server.onPeerChange = { menu.peer = $0 }
                self.menu = menu
                CameraCapture.requestAccess()
                MicrophoneCapture.requestAccess()
            }
            try server.start()
            self.server = server
        } catch {
            Log.error("can't start: \(error)")
            NSApp.terminate(nil)
        }
    }
}
