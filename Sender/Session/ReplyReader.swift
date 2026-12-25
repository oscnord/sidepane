import Foundation

/// Listens to the iMac until the connection ends, and says how it ended.
struct ReplyReader: Sendable {
    let connection: Connection
    let onDone: @Sendable (UInt32, Duration) -> Void
    let onCameraFrame: @Sendable (Data) -> Void
    let onMicrophoneSound: @Sendable (Data, Double) -> Void

    func run() async -> Stream.End {
        await withCheckedContinuation { continuation in
            Thread.start(named: "replies") { continuation.resume(returning: readUntilEnd()) }
        }
    }

    private func readUntilEnd() -> Stream.End {
        do {
            while true {
                let message = try connection.receiveHeader()
                switch MessageKind(rawValue: message.kind) {
                case .done: onDone(message.tag, .microseconds(message.a))
                case .cameraFrame: try onCameraFrame(receiveFrame(message))
                case .microphoneSound: try onMicrophoneSound(connection.receivePayload(of: message), Double(message.a))
                case .ping: break
                case .stop: return .stoppedByDisplay
                default: throw ConnectionError.unexpectedMessage
                }
            }
        } catch {
            return .failed(error)
        }
    }

    private func receiveFrame(_ message: MessageHeader) throws -> Data {
        guard message.length == CameraFrame.byteCount else { throw ConnectionError.unexpectedMessage }
        return try connection.receivePayload(of: message, limit: CameraFrame.byteCount)
    }
}
