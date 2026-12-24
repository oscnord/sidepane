import CoreMedia
import CoreVideo
import IOSurface
import Metal

/// Compresses parts of a captured frame to BC7 on the GPU. One encode at a time.
final class BlockEncoder {
    enum Failure: Error { case noGPU, encoding }

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLComputePipelineState
    private let output: MTLBuffer

    init(panel: Panel) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let output = device.makeBuffer(length: panel.blocks.byteCount, options: .storageModeShared),
              let function = try device.makeLibrary(shader: "BC7").makeFunction(name: "encodeBlocks")
        else { throw Failure.noGPU }
        self.device = device
        self.queue = queue
        self.output = output
        pipeline = try device.makeComputePipelineState(function: function)
    }

    /// The blocks of `area`, row by row. Valid until the next call.
    func encode(_ sample: CMSampleBuffer, area: BlockRect) throws -> UnsafeRawBufferPointer {
        guard let source = texture(for: sample), let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeComputeCommandEncoder()
        else { throw Failure.encoding }
        var region = SIMD4(UInt32(area.x), UInt32(area.y), UInt32(area.width), UInt32(area.height))
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(source, index: 0)
        encoder.setBuffer(output, offset: 0, index: 0)
        encoder.setBytes(&region, length: MemoryLayout.size(ofValue: region), index: 1)
        encoder.dispatchThreads(
            MTLSize(width: area.width, height: area.height, depth: 1),
            threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1)
        )
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        guard commands.status == .completed else { throw Failure.encoding }
        return UnsafeRawBufferPointer(start: output.contents(), count: area.byteCount)
    }

    private func texture(for sample: CMSampleBuffer) -> MTLTexture? {
        guard let image = CMSampleBufferGetImageBuffer(sample),
              let surface = CVPixelBufferGetIOSurface(image)?.takeUnretainedValue()
        else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: IOSurfaceGetWidth(surface), height: IOSurfaceGetHeight(surface), mipmapped: false
        )
        return device.makeTexture(descriptor: descriptor, iosurface: surface, plane: 0)
    }
}
