import Foundation
import Observation

/// Decides when to connect, and what the menu says about it.
@MainActor
@Observable
final class SessionController {
    enum Phase {
        case searching
        case found(DisplayService)
        case connecting(String)
        case showing(String)
    }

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

    var phase: Phase {
        guard let target else { return services.first.map(Phase.found) ?? .searching }
        return isShowing ? .showing(target.name) : .connecting(target.name)
    }

    var isShowing: Bool { stream != nil }
    var display: VirtualDisplay? { displayKeeper.display }

    /// The iMac that will be used as soon as it can be reached.
    var awaitedName: String? {
        connectsAutomatically ? TrustedPeer.current?.name : nil
    }

    private var services: [DisplayService] = []
    /// The iMac this Mac is connected or connecting to.
    private var target: DisplayService?
    private var stream: Stream?
    @ObservationIgnored private let browser = DisplayBrowser()
    @ObservationIgnored private let screenSleep = ScreenSleep()
    @ObservationIgnored private let brightnessKeys = BrightnessKeys()
    @ObservationIgnored private let brightnessIndicator = BrightnessIndicator()
    @ObservationIgnored private let displayKeeper = DisplayKeeper()
    @ObservationIgnored private var connectsAutomatically = true
    @ObservationIgnored private var retryDelay = Duration.zero

    func start() {
        browser.onChange = { [weak self] in self?.servicesChanged($0) }
        browser.start()
        screenSleep.onChange = { [weak self] in self?.screensChanged(isAsleep: $0) }
        SoundSystem.onRestart { [weak self] in self?.soundSystemRestarted() }
        brightnessKeys.isActive = { [weak self] in self?.isPointerOnDisplay ?? false }
        brightnessKeys.onStep = { [weak self] in self?.stepBrightness(by: $0) }
    }

    func connect(to service: DisplayService) {
        guard target == nil else { return }
        connectsAutomatically = true
        problem = nil
        target = service
        Log.info("connecting")
        Task {
            let end = await show(on: service)
            finish(end)
        }
    }

    func disconnect() {
        connectsAutomatically = false
        Log.info("disconnecting")
        stream?.control.disconnect()
    }

    func shutDown() {
        disconnect()
        displayKeeper.remove()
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
        target = nil
        stream = nil
        stats = nil
        switch end {
        case .stoppedByDisplay:
            Log.info("session ended on the iMac")
            connectsAutomatically = false
        case let .failed(error):
            Log.info("session ended: \(error)")
            guard connectsAutomatically else { break }
            problem = explanation(of: error)
            connectsAutomatically = problem == nil
        }
        if !connectsAutomatically { displayKeeper.remove() }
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
                try await stream.playSound(playsSound)
                Log.info(playsSound ? "sound on" : "sound off")
            } catch {
                Log.error("can't send sound: \(error)")
                problem = "The sound can't be sent to the iMac."
            }
        }
    }

    func stepBrightness(by step: Float) {
        brightness = min(max(brightness + step, 0), 1)
        if let display { brightnessIndicator.show(brightness, on: display.id) }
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
