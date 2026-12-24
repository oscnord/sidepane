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
    private let capture: ScreenCapture
    private let camera: CameraFeed?
    private var pointer: PointerTracker?
    private var sound: SoundSender?

    init(link: Link, display: VirtualDisplay) throws {
        connection = link.connection
        canPlaySound = link.welcome.playsSound ?? false
        self.display = display
        control = ControlChannel(connection: connection)
        heartbeat = Heartbeat(connection)
        let sendsCamera = link.welcome.sendsCamera ?? false
        camera = sendsCamera ? CameraFeed { [control] in control.setCamera(isOn: $0) } : nil

        replies = ReplyReader(connection: connection, onDone: { [frames, meter] tag, wait in
            frames.finish(tag).map { meter.record(.now - $0 + wait) }
        }, onCameraFrame: { [camera] in camera?.show($0) })

        let fail: @Sendable (any Error) -> Void = { [connection] error in
            Log.session.info("can't send the picture: \(String(describing: error), privacy: .public)")
            connection.cancel()
        }
        capture = ScreenCapture(panel: display.panel, frames: frames, onStop: fail)
        try FramePump(connection: connection, panel: display.panel, frames: frames, onFailure: fail).start()
    }

    /// Runs until the connection ends, which every failure leads to.
    func run() async -> End {
        async let end = replies.run()
        do {
            try await capture.start(display: display.id, panel: display.panel)
        } catch {
            connection.cancel()
            return .failed(error)
        }
        pointer = PointerTracker(display: display, control: control)
        return await end
    }

    func playSound(_ isOn: Bool) throws {
        sound = nil
        if isOn { sound = try SoundSender(connection: connection, control: control) }
    }

    func stop() {
        // First, because stopping the sound waits for a send that may be stuck.
        connection.cancel()
        pointer = nil
        sound = nil
        capture.stop()
        frames.close()
    }

    func takeStats() -> StreamStats? {
        meter.take()
    }
}
