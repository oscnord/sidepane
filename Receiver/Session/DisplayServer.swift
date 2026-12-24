import AppKit
import Metal

/// Accepts one MacBook at a time over the Thunderbolt cable.
final class DisplayServer: @unchecked Sendable {
    enum Failure: Error { case noScreen }

    @MainActor var onPeerChange: (Peer?) -> Void = { _ in }

    private let panel: Panel
    private let window: PanelWindow
    private let renderer: PanelRenderer
    private let power = PanelPower()
    private let lock = NSLock()
    private var active: Connection?

    @MainActor
    init() throws {
        guard let panel = Panel.local(), let device = MTLCreateSystemDefaultDevice() else { throw Failure.noScreen }
        self.panel = panel
        window = PanelWindow(panel: panel, device: device)
        renderer = try PanelRenderer(layer: window.layer, panel: panel)
        window.onEscape = { [weak self] in self?.stopSession() }
    }

    func start() throws {
        let listener = try Listener(announcing: .local)
        let thread = Thread { [self] in
            while true { serveNext(from: listener) }
        }
        thread.name = "display session"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private func stopSession() {
        lock.withLock { active }.map { connection in
            try? connection.send(.stop)
            connection.cancel()
        }
    }

    private func serveNext(from listener: Listener) {
        do {
            let (connection, address) = try listener.accept()
            guard address.isOverThunderbolt else { return }
            let peer = try greet(connection)
            lock.withLock { active = connection }
            defer { endSession() }
            Log.session.info("showing \(peer.name, privacy: .private)")
            setPeer(peer)
            power.wakeScreen()
            try DisplaySession(connection: connection, panel: panel, renderer: renderer, power: power, onFirstPicture: showWindow).run()
        } catch {
            Log.session.info("session ended: \(String(describing: error), privacy: .public)")
        }
    }

    private func greet(_ connection: Connection) throws -> Peer {
        let hello = try connection.receive(.hello, as: Hello.self)
        if let refusal = refusal(of: hello) {
            try connection.send(.refused, a: refusal.rawValue)
            throw ConnectionError.refused(refusal)
        }
        TrustedPeer.remember(hello.peer)
        try connection.send(.welcome, json: Welcome(peer: .local, panel: panel, brightness: PanelBrightness.current))
        return hello.peer
    }

    private func refusal(of hello: Hello) -> Refusal? {
        guard hello.version == Hello.currentVersion else { return .otherVersion }
        return TrustedPeer.accepts(hello.peer) ? nil : .pairedWithAnother
    }

    private func endSession() {
        lock.withLock { active = nil }
        power.letScreenSleep()
        setPeer(nil)
        Task { @MainActor in window.hide() }
    }

    private func showWindow() {
        Task { @MainActor in window.show() }
    }

    private func setPeer(_ peer: Peer?) {
        Task { @MainActor in onPeerChange(peer) }
    }
}
