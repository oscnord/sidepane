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
        return try Link(connection: connection, welcome: connection.receive(.welcome, as: Welcome.self))
    }
}
