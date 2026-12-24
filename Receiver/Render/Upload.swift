import Metal

/// The changed areas of one picture, one after the other in a buffer.
struct Upload {
    let buffer: MTLBuffer
    private(set) var parts: [(area: BlockRect, offset: Int)] = []
    private var filled = 0

    init(buffer: MTLBuffer) {
        self.buffer = buffer
    }

    /// Room for the blocks of `area`, or nil when the buffer is full.
    mutating func add(_ area: BlockRect) -> UnsafeMutableRawBufferPointer? {
        guard filled + area.byteCount <= buffer.length else { return nil }
        defer { filled += area.byteCount }
        parts.append((area, filled))
        return UnsafeMutableRawBufferPointer(start: buffer.contents() + filled, count: area.byteCount)
    }
}
