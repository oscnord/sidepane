import Foundation

/// Everything that runs while the iMac shows this Mac's extra display.
@MainActor
final class Stream {
    enum End: Sendable {
        case stoppedByDisplay
        case failed(any Error)
    }

    let control: ControlChannel

    private let connection: Connection
    private let display: VirtualDisplay
    private let frames = FrameQueue()
    private let meter = StreamMeter()
    private let heartbeat: Heartbeat
    private let events: AsyncStream<End>
    private let capture: ScreenCapture
    private var pointer: PointerTracker?

    init(link: Link, display: VirtualDisplay) throws {
        connection = link.connection
        self.display = display
        control = ControlChannel(connection: connection)
        heartbeat = Heartbeat(connection)

        let (events, continuation) = AsyncStream.makeStream(of: End.self)
        self.events = events
        let end: @Sendable (End) -> Void = { continuation.yield($0) }
        capture = ScreenCapture(panel: display.panel, frames: frames) { end(.failed($0)) }
        try FramePump(connection: connection, panel: display.panel, frames: frames) { end(.failed($0)) }.start()
        ReplyReader(connection: connection, onDone: { [frames, meter] tag in
            frames.finish(tag).map { meter.record(.now - $0) }
        }, onEnd: end).start()
    }

    /// Runs until the connection or the capture ends.
    func run() async -> End {
        do {
            try await capture.start(display: display.id, panel: display.panel)
        } catch {
            return .failed(error)
        }
        pointer = PointerTracker(display: display, control: control)
        for await end in events { return end }
        return .stoppedByDisplay
    }

    func stop() {
        pointer = nil
        capture.stop()
        frames.close()
        connection.cancel()
    }

    func takeStats() -> StreamStats? {
        meter.take()
    }
}
