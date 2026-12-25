import CoreAudio

/// Plays this Mac's sound on the iMac for as long as it exists. Headphones keep working as usual.
final class SoundSender {
    private let tap: SpeakerTap
    private let level: LevelObserver
    private let control: ControlChannel

    /// Runs off the main thread, because Core Audio can take seconds right after this Mac wakes up.
    init(connection: Connection, control: ControlChannel) async throws {
        guard let speakers = OutputDevice(uid: OutputDevice.builtInSpeakers) else { throw SpeakerTap.Failure.unavailable }
        tap = try SpeakerTap { try? connection.send(.sound, payload: $0) }
        control.startSound(sampleRate: tap.sampleRate)
        level = LevelObserver(speakers) { control.setLevel($0) }
        self.control = control
    }

    deinit {
        control.stopSound()
    }
}

private extension OutputDevice {
    init?(uid: String) {
        var address = AudioObjectPropertyAddress(kAudioHardwarePropertyTranslateUIDToDevice, scope: kAudioObjectPropertyScopeGlobal)
        var name = uid as CFString
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = withUnsafePointer(to: &name) {
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject), &address, UInt32(MemoryLayout<CFString>.size), $0, &size, &device
            )
        }
        guard status == noErr, device != kAudioObjectUnknown else { return nil }
        self.init(id: device)
    }
}
