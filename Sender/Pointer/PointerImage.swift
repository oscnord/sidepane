import AppKit

/// The current cursor as premultiplied BGRA pixels.
struct PointerImage: Sendable {
    let pixels: Data
    let width: Int
    let height: Int
    let hotSpot: CGPoint

    var packedSize: UInt32 { UInt32(width) << 16 | UInt32(height) }
    var packedHotSpot: UInt32 { UInt32(hotSpot.x) << 16 | UInt32(hotSpot.y) }

    @MainActor
    init?(_ cursor: NSCursor, scale: CGFloat) {
        let size = cursor.image.size
        width = Int((size.width * scale).rounded(.up))
        height = Int((size.height * scale).rounded(.up))
        hotSpot = CGPoint(
            x: min(max(cursor.hotSpot.x * scale, 0), CGFloat(width)),
            y: min(max(cursor.hotSpot.y * scale, 0), CGFloat(height))
        )
        guard 1...512 ~= width, 1...512 ~= height, let space = CGColorSpace(name: CGColorSpace.displayP3),
              let context = CGContext(
                  data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
              )
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        cursor.image.draw(in: CGRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()
        guard let data = context.data else { return nil }
        pixels = Data(bytes: data, count: width * height * 4)
    }
}
