import Foundation
import Observation

/// Decides when to connect, and keeps the extra display through short interruptions.
@MainActor
@Observable
final class SessionController {
    enum Phase: Equatable {
        case searching
        case found(DisplayService)
        case connecting(String)
        case showing(String)
    }

    private(set) var phase = Phase.searching
    private(set) var stats: StreamStats?
    private(set) var problem: String?
    var brightness: Float = 1 {
        didSet { stream?.control.setBrightness(brightness) }
    }
    var playsSound = UserDefaults.standard.bool(forKey: "playsSound") {
        didSet {
            UserDefaults.standard.set(playsSound, forKey: "playsSound")
            updateSound()
        }
    }

    var isShowing: Bool {
        if case .showing = phase { true } else { false }
    }

    /// The iMac that will be used as soon as it can be reached.
    var awaitedName: String? {
        connectsAutomatically ? TrustedPeer.current?.name : nil
    }

    @ObservationIgnored private let browser = DisplayBrowser()
    @ObservationIgnored private let screenSleep = ScreenSleep()
    @ObservationIgnored private let brightnessKeys = BrightnessKeys()
    @ObservationIgnored private var services: [DisplayService] = []
    @ObservationIgnored private var connectsAutomatically = true
    @ObservationIgnored private var session: Task<Void, Never>?
    @ObservationIgnored private var stream: Stream?
    @ObservationIgnored private(set) var display: VirtualDisplay?
    @ObservationIgnored private var displayRemoval: Task<Void, Never>?

    func start() {
        browser.onChange = { [weak self] in self?.servicesChanged($0) }
        browser.start()
        screenSleep.onChange = { [weak self] in self?.screensChanged(isAsleep: $0) }
        brightnessKeys.isActive = { [weak self] in self?.isPointerOnDisplay ?? false }
        brightnessKeys.onStep = { [weak self] in self?.stepBrightness(by: $0) }
    }

    func connect(to service: DisplayService) {
        guard session == nil else { return }
        connectsAutomatically = true
        problem = nil
        phase = .connecting(service.name)
        session = Task {
            let end = await show(on: service)
            finish(end)
        }
    }

    func disconnect() {
        connectsAutomatically = false
        stream?.stop()
    }

    func shutDown() {
        disconnect()
        display = nil
    }

    private func show(on service: DisplayService) async -> Stream.End {
        do {
            try ScreenCapture.requirePermission()
            let link = try await Link.open(to: service)
            guard connectsAutomatically else { throw CancellationError() }
            TrustedPeer.remember(link.welcome.peer)
            let display = try display(for: link.welcome)
            defer { removeDisplayLater() }
            let stream = try Stream(link: link, display: display)
            defer { stream.stop() }
            self.stream = stream
            brightness = link.welcome.brightness ?? brightness
            phase = .showing(service.name)
            brightnessKeys.start()
            updateSound()
            let statistics = Task { try await publishStats(of: stream) }
            defer { statistics.cancel() }
            return await stream.run()
        } catch {
            return .failed(error)
        }
    }

    private func finish(_ end: Stream.End) {
        session = nil
        stream = nil
        stats = nil
        switch end {
        case .stoppedByDisplay:
            connectsAutomatically = false
        case let .failed(error):
            Log.session.info("session ended: \(String(describing: error), privacy: .public)")
            guard connectsAutomatically else { break }
            problem = explanation(of: error)
            connectsAutomatically = problem == nil
        }
        if !connectsAutomatically { display = nil }
        updatePhase()
        retryLater()
    }

    private func servicesChanged(_ services: [DisplayService]) {
        self.services = services
        Log.session.info("displays on the cable: \(services.count)")
        guard session == nil else { return }
        updatePhase()
        connectIfTrusted()
    }

    private func screensChanged(isAsleep: Bool) {
        stream?.control.setPanelAwake(!isAsleep)
        if !isAsleep { connectIfTrusted() }
    }

    private func updatePhase() {
        phase = services.first.map(Phase.found) ?? .searching
    }

    private func connectIfTrusted() {
        guard session == nil, connectsAutomatically, !screenSleep.isAsleep, let trusted = TrustedPeer.current,
              let service = services.first(where: { $0.id == trusted.id }) else { return }
        connect(to: service)
    }

    private func retryLater() {
        Task {
            try? await Task.sleep(for: .seconds(1))
            connectIfTrusted()
        }
    }

    private func publishStats(of stream: Stream) async throws {
        while true {
            try await Task.sleep(for: .seconds(1))
            stats = stream.takeStats()
            if let stats { Log.session.debug("\(stats.framesPerSecond) fps, \(stats.milliseconds) ms") }
        }
    }
}

private extension SessionController {
    /// Reuses the display from a moment ago, so windows stay where they were.
    func display(for welcome: Welcome) throws -> VirtualDisplay {
        displayRemoval?.cancel()
        if let display, display.panel == welcome.panel { return display }
        display = nil
        let display = try VirtualDisplay(panel: welcome.panel, peer: welcome.peer)
        self.display = display
        return display
    }

    func removeDisplayLater() {
        displayRemoval?.cancel()
        displayRemoval = Task {
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled else { return }
            display = nil
        }
    }

    var isPointerOnDisplay: Bool {
        guard stream != nil, let display else { return false }
        return PointerTracker.location.flatMap(display.pixel(at:)) != nil
    }

    func updateSound() {
        guard let stream else { return }
        problem = nil
        guard stream.canPlaySound else {
            if playsSound { problem = "Update Sidepane Display on the iMac to play sound." }
            return
        }
        Task {
            let isAllowed = playsSound ? await SoundPermission.request() : true
            guard isAllowed else {
                playsSound = false
                problem = "Allow Sidepane in System Settings, Privacy & Security, System Audio Recording Only."
                return
            }
            guard stream === self.stream else { return }
            do {
                try stream.playSound(playsSound)
            } catch {
                problem = "The sound can't be sent to the iMac."
            }
        }
    }

    func stepBrightness(by step: Float) {
        brightness = min(max(brightness + step, 0), 1)
    }
}

/// What the user has to do, or nil when trying again is enough.
private func explanation(of error: any Error) -> String? {
    switch error {
    case ScreenCapture.Failure.notPermitted:
        "Allow Sidepane in System Settings, Privacy & Security, Screen & System Audio Recording."
    case ConnectionError.refused(.pairedWithAnother):
        "The iMac is paired with another Mac. Choose Forget in its menu."
    case ConnectionError.refused(.otherVersion):
        "Sidepane and Sidepane Display have different versions. Update both."
    case VirtualDisplay.Failure.unavailable:
        "macOS couldn't create the extra display."
    default:
        nil
    }
}
