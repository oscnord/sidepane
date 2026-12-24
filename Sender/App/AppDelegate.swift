import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = SessionController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.start()
    }

    /// macOS 27 sometimes starts the app again right after it quits. Removing the extra display first seems to prevent that.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        controller.shutDown()
        Task {
            try? await Task.sleep(for: .seconds(1))
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
