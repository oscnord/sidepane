import CoreMediaIO

/// The stream that Sidepane writes the iMac's frames to.
final class CameraSink: NSObject, CMIOExtensionStreamSource {
    private(set) var stream: CMIOExtensionStream!
    private let onFrame: (CMSampleBuffer) -> Void
    private var feeder: CMIOExtensionClient?
    private var isRunning = false

    init(onFrame: @escaping (CMSampleBuffer) -> Void) {
        self.onFrame = onFrame
        super.init()
        stream = CMIOExtensionStream(
            localizedName: "Sidepane", streamID: CameraIdentity.sink, direction: .sink, clockType: .hostTime, source: self
        )
    }

    var formats: [CMIOExtensionStreamFormat] { [.camera] }
    var availableProperties: Set<CMIOExtensionProperty> {
        [.streamActiveFormatIndex, .streamFrameDuration, .streamSinkBufferQueueSize, .streamSinkBuffersRequiredForStartup]
    }

    func streamProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionStreamProperties {
        let result = CMIOExtensionStreamProperties(dictionary: [:])
        result.activeFormatIndex = 0
        result.frameDuration = CMIOExtensionStreamFormat.camera.minFrameDuration
        result.sinkBufferQueueSize = 2
        result.sinkBuffersRequiredForStartup = 1
        return result
    }

    func setStreamProperties(_ properties: CMIOExtensionStreamProperties) throws {}

    func authorizedToStartStream(for client: CMIOExtensionClient) -> Bool {
        feeder = client
        return true
    }

    func startStream() throws {
        isRunning = true
        receiveNext()
    }

    func stopStream() throws {
        isRunning = false
    }

    private func receiveNext() {
        guard isRunning, let feeder else { return }
        stream.consumeSampleBuffer(from: feeder) { [weak self] frame, number, _, _, _ in
            guard let self else { return }
            if let frame {
                onFrame(frame)
                let now = UInt64(CMClockGetTime(CMClockGetHostTimeClock()).seconds * Double(NSEC_PER_SEC))
                stream.notifyScheduledOutputChanged(.init(sequenceNumber: number, hostTimeInNanoseconds: now))
            }
            receiveNext()
        }
    }
}
