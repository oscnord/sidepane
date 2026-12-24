import Darwin

struct SocketAddress: @unchecked Sendable {
    private(set) var storage: sockaddr_in6

    init(_ storage: sockaddr_in6) {
        self.storage = storage
    }

    static func any(port: UInt16 = 0) -> SocketAddress {
        var storage = sockaddr_in6()
        storage.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
        storage.sin6_family = sa_family_t(AF_INET6)
        storage.sin6_port = port.bigEndian
        return SocketAddress(storage)
    }

    var port: UInt16 {
        get { UInt16(bigEndian: storage.sin6_port) }
        set { storage.sin6_port = newValue.bigEndian }
    }

    /// A link-local address carries the interface it was reached through.
    var isOverThunderbolt: Bool {
        isThunderboltBridge(interface: storage.sin6_scope_id)
    }

    func withSockaddr<Result>(_ body: (UnsafePointer<sockaddr>, socklen_t) -> Result) -> Result {
        withUnsafePointer(to: storage) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                body($0, socklen_t(MemoryLayout<sockaddr_in6>.size))
            }
        }
    }

    static func filled(by body: (UnsafeMutablePointer<sockaddr>, UnsafeMutablePointer<socklen_t>) -> Int32) -> (Int32, SocketAddress) {
        var storage = sockaddr_in6()
        var length = socklen_t(MemoryLayout<sockaddr_in6>.size)
        let result = withUnsafeMutablePointer(to: &storage) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { body($0, &length) }
        }
        return (result, SocketAddress(storage))
    }
}

func isThunderboltBridge(interface index: UInt32) -> Bool {
    var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
    guard if_indextoname(index, &name) != nil else { return false }
    return name.starts(with: "bridge".utf8CString.dropLast())
}
