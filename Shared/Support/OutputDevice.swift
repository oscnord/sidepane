import AudioToolbox
import CoreAudio

/// A device that plays sound.
struct OutputDevice: Equatable, Sendable {
    struct Level: Equatable, Sendable {
        var volume: Float
        var isMuted: Bool
    }

    static let builtInSpeakers = "BuiltInSpeakerDevice"

    let id: AudioObjectID

    static var current: OutputDevice? {
        AudioObjectID(kAudioObjectSystemObject)
            .read(kAudioHardwarePropertyDefaultOutputDevice, default: AudioObjectID(kAudioObjectUnknown))
            .flatMap { $0 == kAudioObjectUnknown ? nil : OutputDevice(id: $0) }
    }

    var level: Level? {
        get {
            id.read(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope: kAudioObjectPropertyScopeOutput, default: Float(0))
                .map { Level(volume: $0, isMuted: isMuted) }
        }
        nonmutating set {
            guard let newValue else { return }
            id.write(newValue.volume, to: kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope: kAudioObjectPropertyScopeOutput)
            id.write(UInt32(newValue.isMuted ? 1 : 0), to: kAudioDevicePropertyMute, scope: kAudioObjectPropertyScopeOutput)
        }
    }

    private var isMuted: Bool {
        id.read(kAudioDevicePropertyMute, scope: kAudioObjectPropertyScopeOutput, default: UInt32(0)) == 1
    }
}

extension AudioObjectID {
    func read<Value: BitwiseCopyable>(
        _ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
        default value: Value
    ) -> Value? {
        var address = AudioObjectPropertyAddress(selector, scope: scope)
        var value = value
        var size = UInt32(MemoryLayout<Value>.size)
        return AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    func write<Value: BitwiseCopyable>(_ value: Value, to selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope) {
        var address = AudioObjectPropertyAddress(selector, scope: scope)
        var value = value
        AudioObjectSetPropertyData(self, &address, 0, nil, UInt32(MemoryLayout<Value>.size), &value)
    }
}

extension AudioObjectPropertyAddress {
    init(_ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope) {
        self.init(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
}
