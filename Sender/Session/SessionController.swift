import Foundation
import Observation

/// Decides when to connect, and what the menu says about it.
@MainActor
@Observable
final class SessionController {
    enum Phase {
        case searching, found, connecting, showing
    }

    private(set) var stats: StreamStats?
    private(set) var history = StreamHistory()
    private(set) var problem: Problem?
    var brightness: Float = 1 {
        didSet { stream?.control.setBrightness(brightness) }
    }
    var playsSound = UserDefaults.standard.bool(forKey: "playsSound") {
        didSet {
            UserDefaults.standard.set(playsSound, forKey: "playsSound")
            updateSound()
        }
    }

    var phase: Phase {
        guard target != nil else { return found == nil ? .searching : .found }
        return isShowing ? .showing : .connecting
    }

    var isShowing: Bool { stream != nil }
    var display: VirtualDisplay? { displayKeeper.display }

    /// The iMac in use, on the cable or remembered.
    var displayName: String? { (target ?? found)?.name ?? TrustedPeer.current?.name }

    /// False for an iMac this Mac hasn't used before.
    var isKnown: Bool {
        guard let trusted = TrustedPeer.current else { return false }
        return found.map { $0.id == trusted.id } ?? true
    }

    /// Whether the user wants to use the iMac. The phase follows when it can.
    var isWanted: Bool {
        get { connectsAutomatically && (target != nil || isKnown) }
        set { newValue ? connect() : disconnect() }
    }

    private var services: [DisplayService] = []
    private var found: DisplayService? {
        services.first { $0.id == TrustedPeer.current?.id } ?? services.first
    }
    /// The iMac this Mac is connected or connecting to.
    private var target: DisplayService?
    private var stream: Stream?
    private var connectsAutomatically = true
    @ObservationIgnored private let browser = DisplayBrowser()
    @ObservationIgnored private let screenSleep = ScreenSleep()
    @ObservationIgnored private let brightnessKeys = BrightnessKeys()
    @ObservationIgnored private let brightnessIndicator = BrightnessIndicator()
    @ObservationIgnored private let displayKeeper = DisplayKeeper()
    @ObservationIgnored private var retryDelay = Duration.zero

    func start() {
        browser.onChange = { [weak self] in self?.servicesChanged($0) }
        browser.start()
        screenSleep.onChange = { [weak self] in self?.screensChanged(isAsleep: $0) }
        SoundSystem.onRestart { [weak self] in self?.soundSystemRestarted() }
        brightnessKeys.isActive = { [weak self] in self?.isPointerOnDisplay ?? false }
        brightnessKeys.onStep = { [weak self] in self?.stepBrightness(by: $0) }
    }

    func shutDown() {
        disconnect()
        displayKeeper.remove()
    }

    private func connect() {
        connectsAutomatically = true
        problem = nil
        if let found { connect(to: found) }
    }

    private func connect(to service: DisplayService) {
        guard target == nil else { return }
        target = service
        Log.info("connecting")
        Task {
            let end = await show(on: service)
            finish(end)
        }
    }

    private func disconnect() {
        connectsAutomatically = false
        Log.info("disconnecting")
        guard let stream else { return displayKeeper.remove() }
        stream.control.disconnect()
    }

    private func show(on service: DisplayService) async -> Stream.End {
        do {
            try ScreenCapture.requirePermission()
            let link = try await Link.open(to: service)
            guard connectsAutomatically else { throw CancellationError() }
            if PlugWake.isRecent { UserActivity.declare() }
            TrustedPeer.remember(link.welcome.peer)
            let display = try displayKeeper.display(for: link.welcome)
            defer { displayKeeper.removeLater() }
            let stream = try Stream(link: link, display: display, microphone: displayKeeper.microphone)
            defer { stream.stop() }
            self.stream = stream
            Log.info("showing")
            brightness = link.welcome.brightness ?? brightness
            brightnessKeys.start()
            updateSound()
            let statistics = Task { try await publishStats(of: stream) }
            defer { statistics.cancel() }
            let start = ContinuousClock.now
            let end = await stream.run()
            if start.duration(to: .now) > .milliseconds(100) { retryDelay = .zero }
            return end
        } catch {
            return .failed(error)
        }
    }

    private func finish(_ end: Stream.End) {
        if isShowing { history.addInterruption() }
        target = nil
        stream = nil
        stats = nil
        problem = nil
        switch end {
        case .stoppedByDisplay:
            Log.info("session ended on the iMac")
            connectsAutomatically = false
        case let .failed(error):
            Log.info("session ended: \(error)")
            guard connectsAutomatically else { break }
            problem = Problem(endingSession: error)
            connectsAutomatically = problem == nil
        }
        if !connectsAutomatically {
            displayKeeper.remove()
            history = StreamHistory()
        }
        retryLater()
    }

    private func servicesChanged(_ services: [DisplayService]) {
        self.services = services
        Log.info("displays on the cable: \(services.count)")
        connectIfTrusted()
    }

    private func screensChanged(isAsleep: Bool) {
        Log.info(isAsleep ? "screens asleep" : "screens awake")
        stream?.control.setPanelAwake(!isAsleep)
        guard !isAsleep else { return }
        Task { await stream?.showPicture() }
        connectIfTrusted()
    }

    /// The tap and the microphone are gone then, and a new session makes them again.
    private func soundSystemRestarted() {
        Log.info("sound system restarted")
        Task {
            // It finds the devices one by one.
            try? await Task.sleep(for: .seconds(3))
            displayKeeper.forgetMicrophone()
            stream?.interrupt()
        }
    }

    private func connectIfTrusted() {
        guard target == nil, connectsAutomatically, !screenSleep.isAsleep || PlugWake.isRecent, let trusted = TrustedPeer.current,
              let service = services.first(where: { $0.id == trusted.id }) else { return }
        connect(to: service)
    }

    /// At once after a session that lasted, then after longer and longer pauses.
    private func retryLater() {
        let delay = retryDelay
        retryDelay = min(max(delay * 2, .milliseconds(100)), .seconds(1))
        Task {
            try? await Task.sleep(for: delay)
            connectIfTrusted()
        }
    }

    private func publishStats(of stream: Stream) async throws {
        while true {
            try await Task.sleep(for: .seconds(1))
            let latest = stream.takeStats()
            stats = latest.framesPerSecond > 0 ? latest : nil
            history.add(latest)
            if !latest.isIdle { Log.debug("\(latest)") }
        }
    }
}

private extension SessionController {
    var isPointerOnDisplay: Bool {
        guard isShowing, let display else { return false }
        return PointerTracker.location.flatMap(display.pixel(at:)) != nil
    }

    func updateSound() {
        guard let stream else { return }
        problem = nil
        guard stream.canPlaySound else {
            if playsSound { problem = .soundNeedsUpdate }
            return
        }
        Task {
            let isAllowed = playsSound ? await SoundPermission.request() : true
            guard stream === self.stream else { return }
            guard isAllowed else {
                playsSound = false
                problem = .soundNotAllowed
                return
            }
            do {
                try await stream.playSound(playsSound)
                Log.info(playsSound ? "sound on" : "sound off")
            } catch {
                Log.error("can't send sound: \(error)")
                if stream === self.stream { problem = .soundFailed }
            }
        }
    }

    func stepBrightness(by step: Float) {
        brightness = min(max(brightness + step, 0), 1)
        if let display { brightnessIndicator.show(brightness, on: display.id) }
    }
}
