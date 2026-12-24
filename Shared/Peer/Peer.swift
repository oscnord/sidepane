import Foundation

struct Peer: Codable, Equatable, Sendable {
    let id: UUID
    let name: String

    static let local = Peer(id: storedID(), name: Host.current().localizedName ?? "Mac")

    private static func storedID() -> UUID {
        let key = "peerID"
        if let id = UserDefaults.standard.string(forKey: key).flatMap(UUID.init) { return id }
        let id = UUID()
        UserDefaults.standard.set(id.uuidString, forKey: key)
        return id
    }
}

/// The one Mac this Mac connects with, remembered from the first connection.
enum TrustedPeer {
    private static let key = "trustedPeer"

    static var current: Peer? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Peer.self, from: $0) }
    }

    static func remember(_ peer: Peer) {
        UserDefaults.standard.set(try? JSONEncoder().encode(peer), forKey: key)
    }

    static func forget() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    static func accepts(_ peer: Peer) -> Bool {
        current.map { $0.id == peer.id } ?? true
    }
}
