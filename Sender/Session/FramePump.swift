import Foundation

/// Encodes and sends frames on its own thread until the queue closes.
final class FramePump: @unchecked Sendable {
    /// Small enough that a pointer message never waits long behind a frame.
    private static let stripBytes = 1 << 20

    private let connection: Connection
    private let encoder: BlockEncoder
    private let frames: FrameQueue
    private let onFailure: @Sendable (Error) -> Void

    init(connection: Connection, panel: Panel, frames: FrameQueue, onFailure: @escaping @Sendable (Error) -> Void) throws {
        self.connection = connection
        self.frames = frames
        self.onFailure = onFailure
        encoder = try BlockEncoder(panel: panel)
    }

    func start() {
        let thread = Thread { [self] in
            do {
                while let (tag, frame) = frames.next() { try send(frame, tag: tag) }
            } catch {
                onFailure(error)
            }
        }
        thread.name = "frame pump"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private func send(_ frame: CapturedFrame, tag: UInt32) throws {
        let blocks = try encoder.encode(frame.sample, area: frame.changed)
        var offset = 0
        for strip in frame.changed.strips(maxBytes: Self.stripBytes) {
            let bytes = UnsafeRawBufferPointer(rebasing: blocks[offset..<offset + strip.byteCount])
            try connection.send(.tiles, tag: tag, a: strip.packedOrigin, b: strip.packedSize, payload: bytes)
            offset += strip.byteCount
        }
        try connection.send(.present, tag: tag)
    }
}
