/// Keeps the extra display and the microphone through short interruptions, so windows stay where they were and calls go on.
@MainActor
final class DisplayKeeper {
    private(set) var display: VirtualDisplay? {
        didSet {
            guard (display == nil) != (oldValue == nil) else { return }
            Log.info(display == nil ? "extra display removed" : "extra display created")
        }
    }
    private(set) var microphone: MicrophoneFeed?
    private var removal: Task<Void, any Error>?

    func display(for welcome: Welcome) throws -> VirtualDisplay {
        removal?.cancel()
        if microphone == nil, welcome.sendsMicrophone == true { microphone = MicrophoneFeed() }
        if let display, display.panel == welcome.panel { return display }
        display = nil
        let display = try VirtualDisplay(panel: welcome.panel, peer: welcome.peer)
        self.display = display
        return display
    }

    func removeLater() {
        removal = Task {
            try await Task.sleep(for: .seconds(10))
            remove()
        }
    }

    func remove() {
        display = nil
        microphone?.hide()
        microphone = nil
    }

    /// For when the driver has started over, which hides the microphone too.
    func forgetMicrophone() {
        microphone = nil
    }
}
