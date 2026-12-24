import Foundation
import os
@preconcurrency import Metal
import QuartzCore

/// Keeps the picture as a BC7 texture and draws it, with the pointer on top, to the panel.
final class PanelRenderer: @unchecked Sendable {
    enum Failure: Error { case noGPU, unsupportedGPU }

    private let device: MTLDevice
    private let pool: UploadPool
    private let layer: CAMetalLayer
    private let size: CGSize
    private let queue: MTLCommandQueue
    private let picture: MTLTexture
    private let picturePipeline: MTLRenderPipelineState
    private let pointerPipeline: MTLRenderPipelineState

    /// Seconds from receiving a picture to showing it, for the latest one shown.
    private let showDelay = OSAllocatedUnfairLock(initialState: 0.0)

    /// Guards the fields below.
    private let drawing = DispatchQueue(label: "drawing", qos: .userInteractive)
    private var pointer = PointerSprite()
    private var drawnCount = 0
    private var isShowing = false
    private var isStale = false
    private var newPictureTime: CFTimeInterval?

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

    /// Waits until the GPU has finished with an earlier one. Goes to either `draw` or `discard`.
    func makeUpload() -> Upload {
        Upload(buffer: pool.take())
    }

    func discard(_ upload: Upload) {
        pool.give(upload.buffer)
    }

    /// `completion` runs once the picture is on the GPU, and gets the time it probably still takes to show it.
    func draw(_ upload: Upload, completion: @escaping @Sendable (CFTimeInterval) -> Void) {
        let start = CACurrentMediaTime(), buffer = upload.buffer
        guard let commands = queue.makeCommandBuffer() else { return discard(upload) }
        copy(upload, with: commands)
        commands.addCompletedHandler { [pool, showDelay] _ in
            pool.give(buffer)
            completion(max(0, showDelay.withLock { $0 } - (CACurrentMediaTime() - start)))
        }
        commands.commit()
        drawing.async { [self] in
            newPictureTime = start
            render()
        }
    }

    func movePointer(to position: CGPoint?) {
        drawing.async { [self] in
            pointer.position = position
            render()
        }
    }

    func setPointerImage(_ pixels: Data, shape: PointerShape) {
        drawing.async { [self] in
            pointer.setImage(pixels, shape: shape, device: device)
            render()
        }
    }

    /// Doesn't draw, because that would hold up the first picture of the next session.
    func forgetPointer() {
        drawing.async { [self] in pointer.position = nil }
    }

    private func copy(_ upload: Upload, with commands: MTLCommandBuffer) {
        guard let blit = commands.makeBlitCommandEncoder() else { return }
        for (area, offset) in upload.parts {
            blit.copy(
                from: upload.buffer, sourceOffset: offset,
                sourceBytesPerRow: area.bytesPerRow, sourceBytesPerImage: area.byteCount,
                sourceSize: MTLSize(width: area.width * 4, height: area.height * 4, depth: 1),
                to: picture, destinationSlice: 0, destinationLevel: 0,
                destinationOrigin: MTLOrigin(x: area.x * 4, y: area.y * 4, z: 0)
            )
        }
        blit.endEncoding()
    }

    /// Only one picture waits for the panel's refresh at a time, because every other one in line adds a refresh of delay.
    private func render() {
        guard !isShowing else { return isStale = true }
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(picturePipeline)
        encoder.setFragmentTexture(picture, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        drawPointer(with: encoder)
        encoder.endEncoding()
        awaitShowing(of: drawable)
        commands.present(drawable)
        commands.commit()
    }

    private func awaitShowing(of drawable: CAMetalDrawable) {
        isShowing = true
        isStale = false
        drawnCount += 1
        let number = drawnCount
        let finish: @Sendable () -> Void = { [weak self] in self?.finishShowing(number) }
        drawable.addPresentedHandler { [drawing, showDelay, newPictureTime] shown in
            // A picture that was never shown has no time, and one from before the screen slept has a late one.
            if let newPictureTime, 0..<1 ~= shown.presentedTime - newPictureTime {
                showDelay.withLock { $0 = shown.presentedTime - newPictureTime }
            }
            drawing.async(execute: finish)
        }
        newPictureTime = nil
        // The handler may never run while the window is hidden or the screen sleeps.
        drawing.asyncAfter(deadline: .now() + 0.1, execute: finish)
    }

    private func finishShowing(_ number: Int) {
        guard isShowing, number == drawnCount else { return }
        isShowing = false
        guard isStale else { return }
        render()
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
