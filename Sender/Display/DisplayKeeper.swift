/// Keeps the extra display through short interruptions, so windows stay where they were.
@MainActor
final class DisplayKeeper {
    private(set) var display: VirtualDisplay? {
        didSet {
            guard (display == nil) != (oldValue == nil) else { return }
            Log.info(display == nil ? "extra display removed" : "extra display created")
        }
    }
    private var removal: Task<Void, any Error>?

    func display(for welcome: Welcome) throws -> VirtualDisplay {
        removal?.cancel()
        if let display, display.panel == welcome.panel { return display }
        display = nil
        let display = try VirtualDisplay(panel: welcome.panel, peer: welcome.peer)
        self.display = display
        return display
    }

    func removeLater() {
        removal = Task {
            try await Task.sleep(for: .seconds(10))
            display = nil
        }
    }

    func remove() {
        display = nil
    }
}
