import Darwin
import Foundation
import os

enum ConnectionError: Error {
    case closed
    case failed(errno: Int32)
    case oversized
    case unexpectedMessage
    case refused(Refusal)
}

/// A TCP connection carrying framed messages. Any thread may send; one thread receives.
final class Connection: @unchecked Sendable {
    static let timeout = 3

    private let descriptor: Int32
    /// Takes turns, unlike a lock, so sound and pointer never wait for a whole picture.
    private let sending = DispatchQueue(label: "sending", qos: .userInteractive)
    private let isCancelled = OSAllocatedUnfairLock(initialState: false)

    init(descriptor: Int32) {
        self.descriptor = descriptor
        setOption(SOL_SOCKET, SO_NOSIGPIPE, Int32(1))
        setOption(IPPROTO_TCP, TCP_NODELAY, Int32(1))
        setOption(SOL_SOCKET, SO_SNDBUF, Int32(4 << 20))
        setOption(SOL_SOCKET, SO_RCVBUF, Int32(4 << 20))
        giveUpReceiving(after: .seconds(Self.timeout))
        setOption(SOL_SOCKET, SO_SNDTIMEO, timeval(tv_sec: Self.timeout, tv_usec: 0))
    }

    deinit {
        close(descriptor)
    }

    static func open(to address: SocketAddress) throws -> Connection {
        let descriptor = socket(AF_INET6, SOCK_STREAM, 0)
        guard descriptor >= 0 else { throw ConnectionError.failed(errno: errno) }
        let connection = Connection(descriptor: descriptor)
        connection.setOption(IPPROTO_TCP, TCP_CONNECTIONTIMEOUT, Int32(timeout))
        guard address.withSockaddr({ connect(descriptor, $0, $1) }) == 0 else {
            throw ConnectionError.failed(errno: errno)
        }
        return connection
    }

    func giveUpReceiving(after silence: Duration) {
        let (seconds, attoseconds) = silence.components
        setOption(SOL_SOCKET, SO_RCVTIMEO, timeval(tv_sec: Int(seconds), tv_usec: Int32(attoseconds / 1_000_000_000_000)))
    }

    /// Unblocks any thread using the connection; it can't be used afterwards. False if that was already so.
    @discardableResult
    func cancel() -> Bool {
        shutdown(descriptor, SHUT_RDWR)
        return isCancelled.withLock { isCancelled in
            defer { isCancelled = true }
            return !isCancelled
        }
    }

    private func setOption<Value>(_ level: Int32, _ name: Int32, _ value: Value) {
        withUnsafeBytes(of: value) { bytes in
            _ = setsockopt(descriptor, level, name, bytes.baseAddress, socklen_t(bytes.count))
        }
    }
}

extension Connection {
    func send(
        _ kind: MessageKind,
        tag: UInt32 = 0,
        a: UInt32 = 0,
        b: UInt32 = 0,
        payload: UnsafeRawBufferPointer = UnsafeRawBufferPointer(start: nil, count: 0)
    ) throws {
        let header = MessageHeader(kind: kind.rawValue, tag: tag, a: a, b: b, length: UInt32(payload.count))
        do {
            try sending.sync { try withUnsafeBytes(of: header) { try write([$0, payload]) } }
        } catch {
            // Another message can't follow half of this one.
            if cancel() { Log.info("can't send \(kind): \(error)") }
            throw error
        }
    }

    func send(_ kind: MessageKind, json value: some Encodable) throws {
        try JSONEncoder().encode(value).withUnsafeBytes { try send(kind, payload: $0) }
    }

    private func write(_ buffers: [UnsafeRawBufferPointer]) throws {
        var pending = buffers.filter { !$0.isEmpty }
        while !pending.isEmpty {
            let vectors = pending.map {
                iovec(iov_base: UnsafeMutableRawPointer(mutating: $0.baseAddress), iov_len: $0.count)
            }
            let written = writev(descriptor, vectors, Int32(vectors.count))
            if written < 0, errno == EINTR { continue }
            guard written > 0 else { throw ConnectionError.failed(errno: errno) }
            pending = pending.dropping(bytes: written)
        }
    }
}

extension Connection {
    func receiveHeader() throws -> MessageHeader {
        var header = MessageHeader()
        try withUnsafeMutableBytes(of: &header) { try receive(into: $0) }
        return header
    }

    func receive(into buffer: UnsafeMutableRawBufferPointer) throws {
        var offset = 0
        while offset < buffer.count {
            let count = recv(descriptor, buffer.baseAddress! + offset, buffer.count - offset, MSG_WAITALL)
            if count < 0, errno == EINTR { continue }
            guard count != 0 else { throw ConnectionError.closed }
            guard count > 0 else { throw ConnectionError.failed(errno: errno) }
            offset += count
        }
    }

    func receivePayload(of header: MessageHeader, limit: Int = 64 << 10) throws -> Data {
        guard header.length <= limit else { throw ConnectionError.oversized }
        var data = Data(count: Int(header.length))
        try data.withUnsafeMutableBytes { try receive(into: $0) }
        return data
    }

    func receive<Value: Decodable>(_ kind: MessageKind, as type: Value.Type) throws -> Value {
        let header = try receiveHeader()
        guard header.kind != MessageKind.refused.rawValue else {
            throw ConnectionError.refused(Refusal(rawValue: header.a) ?? .pairedWithAnother)
        }
        guard header.kind == kind.rawValue else { throw ConnectionError.unexpectedMessage }
        return try JSONDecoder().decode(type, from: receivePayload(of: header))
    }
}

private extension [UnsafeRawBufferPointer] {
    func dropping(bytes: Int) -> Self {
        var remaining = bytes
        return compactMap { buffer in
            let dropped = Swift.min(remaining, buffer.count)
            remaining -= dropped
            return dropped == buffer.count ? nil : UnsafeRawBufferPointer(rebasing: buffer[dropped...])
        }
    }
}
