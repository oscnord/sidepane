import CoreGraphics
import Foundation
import Metal

struct PointerSprite {
    static let maxSide = 512

    var position: CGPoint?
    private(set) var image: MTLTexture?
    private var hotSpot = CGPoint.zero

    /// `pixels` is premultiplied BGRA.
    mutating func setImage(_ pixels: Data, width: Int, height: Int, hotSpot: CGPoint, device: MTLDevice) {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false
        )
        guard let texture = device.makeTexture(descriptor: descriptor) else { return }
        pixels.withUnsafeBytes {
            texture.replace(
                region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                withBytes: $0.baseAddress!, bytesPerRow: width * 4
            )
        }
        image = texture
        self.hotSpot = hotSpot
    }

    /// Origin and size as fractions of a screen of `size` pixels.
    func frame(in size: CGSize) -> SIMD4<Float>? {
        guard let position, let image else { return nil }
        return SIMD4(
            Float((position.x - hotSpot.x) / size.width),
            Float((position.y - hotSpot.y) / size.height),
            Float(CGFloat(image.width) / size.width),
            Float(CGFloat(image.height) / size.height)
        )
    }
}
