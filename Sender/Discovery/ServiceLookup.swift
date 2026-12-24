import dnssd
import Foundation

/// Finds the ID, port and link-local address behind a Bonjour name.
@MainActor
final class ServiceLookup {
    private let name: String
    private let interface: UInt32
    private let completion: (DisplayService) -> Void
    private var resolving: DNSServiceHandle?
    private var addressing: DNSServiceHandle?

    init(name: String, domain: String, interface: UInt32, completion: @escaping (DisplayService) -> Void) {
        self.name = name
        self.interface = interface
        self.completion = completion
        let context = Unmanaged.passUnretained(self).toOpaque()
        resolving = DNSServiceHandle { reference in
            DNSServiceResolve(reference, 0, interface, name, DisplayService.type, domain, {
                _, _, _, error, _, host, port, textLength, text, context in
                guard error == kDNSServiceErr_NoError, let host = host.map({ String(cString: $0) }),
                      let id = peerID(length: textLength, text: text) else { return }
                nonisolated(unsafe) let context = context!
                MainActor.assumeIsolated {
                    let lookup = Unmanaged<ServiceLookup>.fromOpaque(context).takeUnretainedValue()
                    lookup.findAddress(of: host, port: UInt16(bigEndian: port), id: id)
                }
            }, context)
        }
    }

    private var id: UUID?
    private var port: UInt16 = 0

    private func findAddress(of host: String, port: UInt16, id: UUID) {
        self.id = id
        self.port = port
        let context = Unmanaged.passUnretained(self).toOpaque()
        addressing = DNSServiceHandle { reference in
            DNSServiceGetAddrInfo(reference, 0, interface, DNSServiceProtocol(kDNSServiceProtocol_IPv6), host, {
                _, flags, _, error, _, address, _, context in
                guard error == kDNSServiceErr_NoError, flags & DNSServiceFlags(kDNSServiceFlagsAdd) != 0,
                      let address, address.pointee.sa_family == sa_family_t(AF_INET6) else { return }
                let storage = UnsafeRawPointer(address).loadUnaligned(as: sockaddr_in6.self)
                nonisolated(unsafe) let context = context!
                MainActor.assumeIsolated {
                    Unmanaged<ServiceLookup>.fromOpaque(context).takeUnretainedValue().finish(storage)
                }
            }, context)
        }
    }

    private func finish(_ storage: sockaddr_in6) {
        var address = SocketAddress(storage)
        guard let id, address.isOverThunderbolt else { return }
        address.port = port
        completion(DisplayService(id: id, name: name, address: address))
    }
}

private func peerID(length: UInt16, text: UnsafePointer<UInt8>?) -> UUID? {
    var valueLength: UInt8 = 0
    guard let value = TXTRecordGetValuePtr(length, text, "id", &valueLength) else { return nil }
    let bytes = UnsafeRawBufferPointer(start: value, count: Int(valueLength))
    return UUID(uuidString: String(decoding: bytes, as: UTF8.self))
}
