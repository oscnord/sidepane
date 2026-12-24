import CoreMediaIO

extension CMIOExtensionStreamFormat {
    static let camera: CMIOExtensionStreamFormat = {
        var description: CMFormatDescription?
        CMVideoFormatDescriptionCreate(
            allocator: nil, codecType: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            width: Int32(CameraIdentity.width), height: Int32(CameraIdentity.height), extensions: nil,
            formatDescriptionOut: &description
        )
        let duration = CMTime(value: 1, timescale: CMTimeScale(CameraIdentity.framesPerSecond))
        return CMIOExtensionStreamFormat(
            formatDescription: description!, maxFrameDuration: duration, minFrameDuration: duration, validFrameDurations: nil
        )
    }()
}

/// The stream that video apps read.
final class CameraSource: NSObject, CMIOExtensionStreamSource {
    var onUseChange: () -> Void = {}
    private(set) var isUsed = false
    private(set) var stream: CMIOExtensionStream!

    override init() {
        super.init()
        stream = CMIOExtensionStream(
            localizedName: "iMac Camera", streamID: CameraIdentity.source, direction: .source, clockType: .hostTime, source: self
        )
    }

    func send(_ frame: CMSampleBuffer) {
        guard isUsed else { return }
        let time = UInt64(frame.presentationTimeStamp.seconds * Double(NSEC_PER_SEC))
        stream.send(frame, discontinuity: [], hostTimeInNanoseconds: time)
    }

    var formats: [CMIOExtensionStreamFormat] { [.camera] }
    var availableProperties: Set<CMIOExtensionProperty> { [.streamActiveFormatIndex, .streamFrameDuration] }

    func streamProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionStreamProperties {
        let result = CMIOExtensionStreamProperties(dictionary: [:])
        result.activeFormatIndex = 0
        result.frameDuration = CMIOExtensionStreamFormat.camera.minFrameDuration
        return result
    }

    func setStreamProperties(_ properties: CMIOExtensionStreamProperties) throws {}
    func authorizedToStartStream(for client: CMIOExtensionClient) -> Bool { true }
    func startStream() throws { setUsed(true) }
    func stopStream() throws { setUsed(false) }

    private func setUsed(_ isUsed: Bool) {
        self.isUsed = isUsed
        onUseChange()
    }
}
