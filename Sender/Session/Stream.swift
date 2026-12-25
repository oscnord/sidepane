import Foundation

/// Everything that runs while the iMac shows this Mac's extra display.
@MainActor
final class Stream {
    enum End: Sendable {
        case stoppedByDisplay
        case failed(any Error)
    }

    let control: ControlChannel
    let canPlaySound: Bool

    private let connection: Connection
    private let display: VirtualDisplay
    private let frames = FrameQueue()
    private let meter = StreamMeter()
    private let heartbeat: Heartbeat
    private let replies: ReplyReader
    private let camera: CameraFeed?
    private let microphone: MicrophoneFeed?
    private var pointer: PointerTracker?
    private var sound: SoundSender?
    private var playsSound = false

    init(link: Link, display: VirtualDisplay, microphone: MicrophoneFeed?) throws {
        connection = link.connection
        canPlaySound = link.welcome.playsSound ?? false
        self.display = display
        self.microphone = microphone
        control = ControlChannel(connection: connection)
        heartbeat = Heartbeat(connection)
        let sendsCamera = link.welcome.sendsCamera ?? false
        camera = sendsCamera ? CameraFeed { [control] in control.setCamera(isOn: $0) } : nil

        replies = ReplyReader(connection: connection, onDone: { [frames, meter] tag, wait in
            frames.finish(tag).map { meter.record(.now - $0 + wait) }
        }, onCameraFrame: { [camera] in camera?.show($0) }, onMicrophoneSound: { microphone?.play($0, sampleRate: $1) })
        microphone?.connect { [control] in control.setMicrophone(isOn: $0) }

        try FramePump(connection: connection, panel: display.panel, frames: frames).start()
    }

    /// Runs until the connection ends, which every failure leads to.
    func run() async -> End {
        async let end = replies.run()
        await showPicture()
        pointer = PointerTracker(display: display, control: control)
        return await end
    }

    /// At the start, and again after the screens have slept.
    func showPicture() async {
        do {
            try await display.capture.deliver(to: frames)
        } catch {
            if connection.cancel() { Log.error("can't capture the display: \(error)") }
        }
    }

    func playSound(_ isOn: Bool) async throws {
        playsSound = isOn
        sound = nil
        guard isOn else { return }
        let started = try await SoundSender(connection: connection, control: control)
        // It may have been switched off in the meantime.
        if playsSound { sound = started }
    }

    /// Ends the session as a broken cable would, so a new one starts at once.
    func interrupt() {
        connection.cancel()
    }

    func stop() {
        connection.cancel()
        microphone?.connect(onUse: nil)
        pointer = nil
        playsSound = false
        sound = nil
        frames.close()
    }

    /// Since the last call.
    func takeStats() -> StreamStats {
        meter.take(skipped: frames.takeSkipped())
    }
}
