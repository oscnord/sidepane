import AVFoundation
import CoreAudio

/// Sends what this Mac's microphone hears for as long as it exists.
final class MicrophoneCapture {
    enum Failure: Error { case notAllowed, noMicrophone }

    private let cycle: DeviceCycle

    /// Asked for early, because the question would be hidden behind the picture later.
    static func requestAccess() {
        AVCaptureDevice.requestAccess(for: .audio) { _ in }
    }

    init(connection: Connection) throws {
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else { throw Failure.notAllowed }
        guard let microphone = AudioObjectID(kAudioObjectSystemObject)
            .read(kAudioHardwarePropertyDefaultInputDevice, default: AudioObjectID(kAudioObjectUnknown)),
            let sampleRate = microphone.read(kAudioDevicePropertyNominalSampleRate, default: 0.0)
        else { throw Failure.noMicrophone }
        cycle = try DeviceCycle(microphone) { input, _ in
            input.pointee.mBuffers.stereoFrames.withUnsafeBytes { try? connection.send(.microphoneSound, a: UInt32(sampleRate), payload: $0) }
        }
        Log.info("microphone on")
    }

    deinit {
        DispatchQueue.global(qos: .userInitiated).async { [cycle] in cycle.stop() }
        Log.info("microphone off")
    }
}

private extension AudioBuffer {
    /// The first two channels, or the only one twice.
    var stereoFrames: [StereoFrame] {
        let samples = UnsafeBufferPointer<Float>(self)
        let channels = Int(mNumberChannels)
        guard channels > 0 else { return [] }
        return stride(from: 0, to: samples.count - channels + 1, by: channels).map {
            StereoFrame(samples[$0], samples[$0 + min(1, channels - 1)])
        }
    }
}
