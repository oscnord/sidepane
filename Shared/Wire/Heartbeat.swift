import Foundation

/// Pings the other side so a dead link shows up as a receive timeout there.
final class Heartbeat {
    private let timer = DispatchSource.makeTimerSource(queue: .global(qos: .userInitiated))

    init(_ connection: Connection) {
        timer.schedule(deadline: .now(), repeating: 1)
        timer.setEventHandler { try? connection.send(.ping) }
        timer.resume()
    }

    deinit {
        timer.cancel()
    }
}
