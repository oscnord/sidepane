import CoreGraphics

/// An area of the picture counted in 4x4-pixel BC7 blocks.
struct BlockRect: Equatable {
    static let bytesPerBlock = 16

    var x: Int
    var y: Int
    var width: Int
    var height: Int

    var bytesPerRow: Int { width * Self.bytesPerBlock }
    var byteCount: Int { bytesPerRow * height }

    func contains(_ other: BlockRect) -> Bool {
        other.width > 0 && other.height > 0
            && other.x >= x && other.y >= y
            && other.x + other.width <= x + width && other.y + other.height <= y + height
    }

    func union(_ other: BlockRect) -> BlockRect {
        let left = min(x, other.x), top = min(y, other.y)
        let right = max(x + width, other.x + other.width), bottom = max(y + height, other.y + other.height)
        return BlockRect(x: left, y: top, width: right - left, height: bottom - top)
    }

    /// Horizontal slices of at most `maxBytes`, always at least one row each.
    func strips(maxBytes: Int) -> [BlockRect] {
        let rows = max(1, maxBytes / bytesPerRow)
        return stride(from: 0, to: height, by: rows).map { offset in
            BlockRect(x: x, y: y + offset, width: width, height: min(rows, height - offset))
        }
    }
}

extension BlockRect {
    init(covering pixels: CGRect) {
        let left = Int(pixels.minX.rounded(.down)) / 4, top = Int(pixels.minY.rounded(.down)) / 4
        let right = (Int(pixels.maxX.rounded(.up)) + 3) / 4, bottom = (Int(pixels.maxY.rounded(.up)) + 3) / 4
        self.init(x: left, y: top, width: right - left, height: bottom - top)
    }

    init(origin: UInt32, size: UInt32) {
        self.init(x: Int(origin >> 16), y: Int(origin & 0xFFFF), width: Int(size >> 16), height: Int(size & 0xFFFF))
    }

    var packedOrigin: UInt32 { UInt32(x) << 16 | UInt32(y) }
    var packedSize: UInt32 { UInt32(width) << 16 | UInt32(height) }

    func clamped(to bounds: BlockRect) -> BlockRect {
        let left = max(x, bounds.x), top = max(y, bounds.y)
        let right = min(x + width, bounds.x + bounds.width), bottom = min(y + height, bounds.y + bounds.height)
        return BlockRect(x: left, y: top, width: max(0, right - left), height: max(0, bottom - top))
    }
}
