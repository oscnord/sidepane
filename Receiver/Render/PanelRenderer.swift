@preconcurrency import Metal
import QuartzCore

/// Keeps the picture as a BC7 texture and draws it, with the pointer on top, to the panel.
/// Used from the session's thread only.
final class PanelRenderer: @unchecked Sendable {
    struct Upload {
        let area: BlockRect
        let offset: Int
    }

    enum Failure: Error { case noGPU, unsupportedGPU }

    let device: MTLDevice
    let pool: UploadPool
    var pointer = PointerSprite()

    private let layer: CAMetalLayer
    private let size: CGSize
    private let queue: MTLCommandQueue
    private let picture: MTLTexture
    private let picturePipeline: MTLRenderPipelineState
    private let pointerPipeline: MTLRenderPipelineState

    init(layer: CAMetalLayer, panel: Panel) throws {
        guard let device = layer.device, let queue = device.makeCommandQueue() else { throw Failure.noGPU }
        let library = try device.makeLibrary(shader: "Panel")
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bc7_rgbaUnorm, width: panel.blocks.width * 4, height: panel.blocks.height * 4, mipmapped: false
        )
        descriptor.storageMode = .private
        guard device.supportsBCTextureCompression, let picture = device.makeTexture(descriptor: descriptor)
        else { throw Failure.unsupportedGPU }
        self.layer = layer
        self.device = device
        self.queue = queue
        self.picture = picture
        size = CGSize(width: panel.pixelsWide, height: panel.pixelsHigh)
        pool = UploadPool(device: device, count: 3, byteCount: panel.blocks.byteCount)
        picturePipeline = try device.makePipeline("picture", in: library, format: layer.pixelFormat)
        pointerPipeline = try device.makePipeline("pointer", in: library, format: layer.pixelFormat, blended: true)
    }

    func draw(_ uploads: [Upload], from buffer: MTLBuffer, completion: @escaping @Sendable () -> Void) {
        guard let commands = queue.makeCommandBuffer() else { return pool.give(buffer) }
        copy(uploads, from: buffer, with: commands)
        commands.addCompletedHandler { [pool] _ in
            pool.give(buffer)
            completion()
        }
        render(with: commands)
        commands.commit()
    }

    func redraw() {
        guard let commands = queue.makeCommandBuffer() else { return }
        render(with: commands)
        commands.commit()
    }

    private func copy(_ uploads: [Upload], from buffer: MTLBuffer, with commands: MTLCommandBuffer) {
        guard let blit = commands.makeBlitCommandEncoder() else { return }
        for upload in uploads {
            let area = upload.area
            blit.copy(
                from: buffer, sourceOffset: upload.offset,
                sourceBytesPerRow: area.bytesPerRow, sourceBytesPerImage: area.byteCount,
                sourceSize: MTLSize(width: area.width * 4, height: area.height * 4, depth: 1),
                to: picture, destinationSlice: 0, destinationLevel: 0,
                destinationOrigin: MTLOrigin(x: area.x * 4, y: area.y * 4, z: 0)
            )
        }
        blit.endEncoding()
    }

    private func render(with commands: MTLCommandBuffer) {
        guard let drawable = layer.nextDrawable() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(picturePipeline)
        encoder.setFragmentTexture(picture, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        drawPointer(with: encoder)
        encoder.endEncoding()
        commands.present(drawable)
    }

    private func drawPointer(with encoder: MTLRenderCommandEncoder) {
        guard var frame = pointer.frame(in: size) else { return }
        encoder.setRenderPipelineState(pointerPipeline)
        encoder.setVertexBytes(&frame, length: MemoryLayout.size(ofValue: frame), index: 0)
        encoder.setFragmentTexture(pointer.image, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
    }
}

private extension MTLDevice {
    func makePipeline(
        _ name: String, in library: MTLLibrary, format: MTLPixelFormat, blended: Bool = false
    ) throws -> MTLRenderPipelineState {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "\(name)Vertex")
        descriptor.fragmentFunction = library.makeFunction(name: "\(name)Fragment")
        let color = descriptor.colorAttachments[0]!
        color.pixelFormat = format
        color.isBlendingEnabled = blended
        color.destinationRGBBlendFactor = .oneMinusSourceAlpha
        color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        return try makeRenderPipelineState(descriptor: descriptor)
    }
}
