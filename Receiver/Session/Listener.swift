import Darwin
import dnssd
import Foundation

/// A listening socket on a free port, announced with Bonjour.
final class Listener: @unchecked Sendable {
    private let descriptor = socket(AF_INET6, SOCK_STREAM, 0)
    private var service: DNSServiceRef?

    init(announcing peer: Peer) throws {
        let bound = SocketAddress.any().withSockaddr { bind(descriptor, $0, $1) }
        guard bound == 0, listen(descriptor, 1) == 0 else { throw ConnectionError.failed(errno: errno) }
        let (_, address) = SocketAddress.filled { getsockname(descriptor, $0, $1) }
        try announce(peer, port: address.port)
    }

    deinit {
        DNSServiceRefDeallocate(service)
        close(descriptor)
    }

    func accept() throws -> (Connection, SocketAddress) {
        let (client, address) = SocketAddress.filled { Darwin.accept(descriptor, $0, $1) }
        guard client >= 0 else { throw ConnectionError.failed(errno: errno) }
        return (Connection(descriptor: client), address)
    }

    private func announce(_ peer: Peer, port: UInt16) throws {
        let entry = Array("id=\(peer.id.uuidString)".utf8)
        let text = [UInt8(entry.count)] + entry
        let status = DNSServiceRegister(
            &service, 0, 0, nil, "_sidepane._tcp", nil, nil, port.bigEndian, UInt16(text.count), text, nil, nil
        )
        guard status == kDNSServiceErr_NoError else { throw ConnectionError.failed(errno: status) }
    }
}
