import Metal

/// Reusable buffers for incoming blocks. `take` waits until the GPU has finished with one.
final class UploadPool: @unchecked Sendable {
    private let condition = NSCondition()
    private var free: [MTLBuffer]

    init(device: MTLDevice, count: Int, byteCount: Int) {
        free = (0..<count).compactMap { _ in device.makeBuffer(length: byteCount, options: .storageModeShared) }
    }

    func take() -> MTLBuffer {
        condition.lock()
        defer { condition.unlock() }
        while free.isEmpty { condition.wait() }
        return free.removeLast()
    }

    func give(_ buffer: MTLBuffer) {
        condition.lock()
        free.append(buffer)
        condition.signal()
        condition.unlock()
    }
}
