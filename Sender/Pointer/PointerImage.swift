import AppKit

/// The current cursor as premultiplied BGRA pixels.
struct PointerImage: Sendable {
    let shape: PointerShape
    let pixels: Data

    @MainActor
    init?(_ cursor: NSCursor, scale: CGFloat) {
        let size = cursor.image.size
        let shape = PointerShape(
            width: Int((size.width * scale).rounded(.up)), height: Int((size.height * scale).rounded(.up)),
            hotSpot: CGPoint(x: cursor.hotSpot.x * scale, y: cursor.hotSpot.y * scale)
        )
        guard let shape, let space = CGColorSpace(name: CGColorSpace.displayP3),
              let context = CGContext(
                  data: nil, width: shape.width, height: shape.height, bitsPerComponent: 8, bytesPerRow: shape.bytesPerRow,
                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
              )
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        cursor.image.draw(in: CGRect(x: 0, y: 0, width: shape.width, height: shape.height))
        NSGraphicsContext.restoreGraphicsState()
        guard let data = context.data else { return nil }
        self.shape = shape
        pixels = Data(bytes: data, count: shape.byteCount)
    }
}
