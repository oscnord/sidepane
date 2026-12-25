import AppKit
import Observation

@MainActor
@Observable
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The MacBook that is connected right now.
    private(set) var peer: Peer?
    @ObservationIgnored private var server: DisplayServer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Log.started()
        do {
            let server = try DisplayServer()
            server.onPeerChange = { [weak self] in self?.peer = $0 }
            requestAccess()
            try server.start()
            self.server = server
        } catch {
            Log.error("can't start: \(error)")
            NSApp.terminate(nil)
        }
    }

    /// Nobody could answer on the login screen.
    private func requestAccess() {
        guard !LoginScreen.isActive else { return }
        CameraCapture.requestAccess()
        MicrophoneCapture.requestAccess()
    }
}
