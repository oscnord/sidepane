@preconcurrency import AVFoundation

/// Sends this Mac's camera for as long as it exists.
final class CameraCapture: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Failure: Error { case notAllowed, noCamera }

    private static var camera: AVCaptureDevice? {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera], mediaType: .video, position: .unspecified)
            .devices.first
    }

    private let connection: Connection
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "camera", qos: .userInitiated)
    private let bytes = UnsafeMutableRawBufferPointer.allocate(byteCount: CameraFrame.byteCount, alignment: 16)

    /// Asked for early, because the question would be hidden behind the picture later.
    static func requestAccess() {
        guard camera != nil else { return }
        AVCaptureDevice.requestAccess(for: .video) { _ in }
    }

    init(connection: Connection) throws {
        self.connection = connection
        super.init()
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { throw Failure.notAllowed }
        guard let camera = Self.camera else { throw Failure.noCamera }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: CameraFrame.format,
            kCVPixelBufferWidthKey as String: CameraIdentity.width,
            kCVPixelBufferHeightKey as String: CameraIdentity.height,
        ]
        output.setSampleBufferDelegate(self, queue: queue)
        session.sessionPreset = .hd1280x720
        try session.addInput(AVCaptureDeviceInput(device: camera))
        session.addOutput(output)
        queue.async { [session] in session.startRunning() }
    }

    deinit {
        queue.async { [session] in session.stopRunning() }
        bytes.deallocate()
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from _: AVCaptureConnection) {
        guard let image = CMSampleBufferGetImageBuffer(sample), CameraFrame.copy(from: image, to: bytes) else { return }
        try? connection.send(.cameraFrame, payload: UnsafeRawBufferPointer(bytes))
    }
}
