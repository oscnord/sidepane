import Foundation

/// Listens to the iMac on its own thread until the connection ends.
final class ReplyReader: Sendable {
    private let connection: Connection
    private let onDone: @Sendable (UInt32, Duration) -> Void
    private let onCameraFrame: @Sendable (Data) -> Void
    private let onEnd: @Sendable (Stream.End) -> Void

    init(
        connection: Connection,
        onDone: @escaping @Sendable (UInt32, Duration) -> Void,
        onCameraFrame: @escaping @Sendable (Data) -> Void,
        onEnd: @escaping @Sendable (Stream.End) -> Void
    ) {
        self.connection = connection
        self.onDone = onDone
        self.onCameraFrame = onCameraFrame
        self.onEnd = onEnd
    }

    func start() {
        let thread = Thread { [self] in onEnd(readUntilEnd()) }
        thread.name = "replies"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private func receiveFrame(_ message: MessageHeader) throws -> Data {
        guard message.length == CameraFrame.byteCount else { throw ConnectionError.unexpectedMessage }
        return try connection.receivePayload(of: message, limit: CameraFrame.byteCount)
    }

    private func readUntilEnd() -> Stream.End {
        do {
            while true {
                let message = try connection.receiveHeader()
                switch MessageKind(rawValue: message.kind) {
                case .done: onDone(message.tag, .microseconds(message.a))
                case .cameraFrame: try onCameraFrame(receiveFrame(message))
                case .ping: break
                case .stop: return .stoppedByDisplay
                default: throw ConnectionError.unexpectedMessage
                }
            }
        } catch {
            return .failed(error)
        }
    }
}
