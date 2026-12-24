import CoreMediaIO
import Foundation

/// Hands the iMac's frames to the camera extension, and tells when an app wants them.
final class CameraFeed: @unchecked Sendable {
    private let onUse: @Sendable (Bool) -> Void
    private let queue = DispatchQueue(label: "camera")
    /// Nil while the camera extension isn't installed.
    private var device: CMIOObjectID?
    private var frames: CMSimpleQueue?
    private var pool: CVPixelBufferPool?
    private lazy var deviceListener: CMIOObjectPropertyListenerBlock = { [weak self] _, _ in self?.findCamera() }
    private lazy var useListener: CMIOObjectPropertyListenerBlock = { [weak self] _, _ in self?.update() }

    init(onUse: @escaping @Sendable (Bool) -> Void) {
        self.onUse = onUse
        let attributes: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: CameraFrame.format, kCVPixelBufferWidthKey: CameraIdentity.width,
            kCVPixelBufferHeightKey: CameraIdentity.height, kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary,
        ]
        CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool)
        var address = CMIOObjectPropertyAddress.devices
        CMIOObjectAddPropertyListenerBlock(.system, &address, queue, deviceListener)
        queue.async { [weak self] in self?.findCamera() }
    }

    func stop() {
        var address = CMIOObjectPropertyAddress.devices
        CMIOObjectRemovePropertyListenerBlock(.system, &address, queue, deviceListener)
        queue.async { [self] in use(nil) }
    }

    func show(_ frame: Data) {
        queue.async { [self] in
            guard let frames, let sample = sample(from: frame) else { return }
            let reference = Unmanaged.passRetained(sample)
            if CMSimpleQueueEnqueue(frames, element: reference.toOpaque()) != noErr { reference.release() }
        }
    }

    private func findCamera() {
        let camera = CMIOObjectID.camera
        guard camera != device else { return }
        use(camera)
    }

    private func use(_ camera: CMIOObjectID?) {
        var address = CMIOObjectPropertyAddress.isUsed
        device.map { _ = CMIOObjectRemovePropertyListenerBlock($0, &address, queue, useListener) }
        close()
        device = camera
        camera.map { _ = CMIOObjectAddPropertyListenerBlock($0, &address, queue, useListener) }
        update()
    }

    private func update() {
        let isUsed = device?.string(.isUsed) == "1"
        guard isUsed != (frames != nil) else { return }
        isUsed ? open() : close()
        onUse(isUsed)
    }

    private func open() {
        guard let device, let sink = device.sink else { return }
        var copy: Unmanaged<CMSimpleQueue>?
        CMIOStreamCopyBufferQueue(sink, { _, _, _ in }, nil, &copy)
        frames = copy?.takeRetainedValue()
        CMIODeviceStartStream(device, sink)
    }

    private func close() {
        guard frames != nil else { return }
        frames = nil
        guard let device, let sink = device.sink else { return }
        CMIODeviceStopStream(device, sink)
    }

    private func sample(from frame: Data) -> CMSampleBuffer? {
        var image: CVPixelBuffer?
        guard let pool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &image) == kCVReturnSuccess, let image,
              frame.withUnsafeBytes({ CameraFrame.copy(from: $0, to: image) }) else { return nil }
        var format: CMFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: image, formatDescriptionOut: &format)
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: CMTimeScale(CameraIdentity.framesPerSecond)),
            presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid
        )
        var sample: CMSampleBuffer?
        guard let format else { return nil }
        CMSampleBufferCreateReadyWithImageBuffer(
            allocator: nil, imageBuffer: image, formatDescription: format, sampleTiming: &timing, sampleBufferOut: &sample
        )
        return sample
    }
}
