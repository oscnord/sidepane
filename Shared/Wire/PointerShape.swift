import CoreGraphics

/// The size in pixels of a cursor's image, and the spot in it that points.
struct PointerShape: Sendable {
    let width: Int
    let height: Int
    let hotSpot: CGPoint

    var bytesPerRow: Int { width * 4 }
    var byteCount: Int { bytesPerRow * height }

    /// Nil for sizes that no cursor has.
    init?(width: Int, height: Int, hotSpot: CGPoint) {
        let sides = 1...512
        guard sides ~= width, sides ~= height else { return nil }
        self.width = width
        self.height = height
        self.hotSpot = CGPoint(x: min(max(hotSpot.x, 0), CGFloat(width)), y: min(max(hotSpot.y, 0), CGFloat(height)))
    }
}

extension PointerShape {
    init?(size: UInt32, hotSpot: UInt32) {
        self.init(
            width: Int(size >> 16), height: Int(size & 0xFFFF),
            hotSpot: CGPoint(x: Int(hotSpot >> 16), y: Int(hotSpot & 0xFFFF))
        )
    }

    var packedSize: UInt32 { UInt32(width) << 16 | UInt32(height) }
    var packedHotSpot: UInt32 { UInt32(hotSpot.x) << 16 | UInt32(hotSpot.y) }
}
