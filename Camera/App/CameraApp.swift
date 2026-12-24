import AppKit
import SystemExtensions

/// Installs or removes the camera extension, says how it went, and quits.
@main
@MainActor
final class CameraApp: NSObject, NSApplicationDelegate {
    private static let delegate = CameraApp()
    private static let identifier = "io.github.oscnord.sidepane.camera.extension"

    static func main() {
        NSApplication.shared.delegate = delegate
        NSApplication.shared.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let request = CommandLine.arguments.contains("--remove")
            ? OSSystemExtensionRequest.deactivationRequest(forExtensionWithIdentifier: Self.identifier, queue: .main)
            : OSSystemExtensionRequest.activationRequest(forExtensionWithIdentifier: Self.identifier, queue: .main)
        request.delegate = self
        OSSystemExtensionManager.shared.submitRequest(request)
    }

    private func finish(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        NSApp.terminate(nil)
    }
}

extension CameraApp: @preconcurrency OSSystemExtensionRequestDelegate {
    func request(
        _ request: OSSystemExtensionRequest, actionForReplacingExtension existing: OSSystemExtensionProperties,
        withExtension new: OSSystemExtensionProperties
    ) -> OSSystemExtensionRequest.ReplacementAction { .replace }

    func requestNeedsUserApproval(_ request: OSSystemExtensionRequest) {
        finish("Allow the camera", "Turn on Sidepane Camera in System Settings, General, Login Items & Extensions, Camera Extensions.")
    }

    func request(_ request: OSSystemExtensionRequest, didFinishWithResult result: OSSystemExtensionRequest.Result) {
        finish("Done", "Quit and reopen Sidepane. Video apps can then choose iMac Camera while the iMac is connected.")
    }

    func request(_ request: OSSystemExtensionRequest, didFailWithError error: any Error) {
        finish("The camera can't be installed", error.localizedDescription)
    }
}
