import CoreAudio
import Foundation

/// Takes the sound meant for this Mac's own speakers, which stay silent for as long as this exists.
final class SpeakerTap {
    let sampleRate: Double

    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var cycle: DeviceCycle?

    /// `onSound` gets interleaved stereo floats.
    init(onSound: @escaping @Sendable (UnsafeRawBufferPointer) -> Void) throws {
        let description = CATapDescription(excludingProcesses: [], deviceUID: OutputDevice.builtInSpeakers, stream: 0)
        description.name = "Sidepane"
        description.isPrivate = true
        description.muteBehavior = .mutedWhenTapped
        AudioHardwareCreateProcessTap(description, &tap)
        guard let format = tap.read(kAudioTapPropertyFormat, default: AudioStreamBasicDescription()),
              format.isInterleavedStereoFloat
        else {
            sampleRate = 0
            throw DeviceCycle.Failure.unavailable
        }
        sampleRate = format.mSampleRate
        AudioHardwareCreateAggregateDevice(Self.device(for: description), &device)
        // Listening must not keep this Mac awake once the sound has stopped.
        AudioObjectID(kAudioObjectSystemObject)
            .write(UInt32(1), to: kAudioHardwarePropertySleepingIsAllowed, scope: kAudioObjectPropertyScopeGlobal)
        cycle = try DeviceCycle(device) { input, _ in
            let sound = input.pointee.mBuffers
            onSound(UnsafeRawBufferPointer(start: sound.mData, count: Int(sound.mDataByteSize)))
        }
    }

    deinit {
        DispatchQueue.global(qos: .userInitiated).async { [tap, device, cycle] in
            cycle?.stop()
            AudioHardwareDestroyAggregateDevice(device)
            AudioHardwareDestroyProcessTap(tap)
        }
    }

    /// A tap can only be read through a device that contains it.
    private static func device(for tap: CATapDescription) -> CFDictionary {
        [
            kAudioAggregateDeviceNameKey: "Sidepane",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceMainSubDeviceKey: OutputDevice.builtInSpeakers,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: OutputDevice.builtInSpeakers]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: tap.uuid.uuidString]],
        ] as CFDictionary
    }
}

private extension AudioStreamBasicDescription {
    var isInterleavedStereoFloat: Bool {
        mChannelsPerFrame == 2 && mBytesPerFrame == 8 && mFormatFlags & kAudioFormatFlagIsFloat != 0
    }
}
