import dnssd
import Foundation

/// A Mac on the other end of the cable that offers its screen.
struct DisplayService: Equatable, Sendable {
    let id: UUID
    let name: String
    let address: SocketAddress

    static let type = "_sidepane._tcp"

    static func == (left: Self, right: Self) -> Bool {
        left.id == right.id && left.name == right.name && left.address.port == right.address.port
    }
}

/// Owns a running dns_sd operation that reports on the main queue.
final class DNSServiceHandle {
    private let reference: DNSServiceRef

    init?(_ start: (UnsafeMutablePointer<DNSServiceRef?>) -> DNSServiceErrorType) {
        var reference: DNSServiceRef?
        guard start(&reference) == kDNSServiceErr_NoError, let reference else { return nil }
        self.reference = reference
        DNSServiceSetDispatchQueue(reference, .main)
    }

    deinit {
        DNSServiceRefDeallocate(reference)
    }
}
