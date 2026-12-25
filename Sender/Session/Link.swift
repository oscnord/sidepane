import Foundation

/// A connection on which both Macs have introduced themselves.
struct Link: Sendable {
    let connection: Connection
    let welcome: Welcome

    static func open(to service: DisplayService) async throws -> Link {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try connect(to: service) })
            }
        }
    }

    private static func connect(to service: DisplayService) throws -> Link {
        let connection = try Connection.open(to: service.address)
        try connection.send(.hello, json: Hello(peer: .local))
        // The answer takes 10 ms, or never comes when this Mac's network filters are just restarting.
        connection.giveUpReceiving(after: .milliseconds(500))
        let welcome = try connection.receive(.welcome, as: Welcome.self)
        connection.giveUpReceiving(after: .seconds(Connection.timeout))
        return Link(connection: connection, welcome: welcome)
    }
}
