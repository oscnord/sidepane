import AudioToolbox
import CoreAudio
import Foundation

/// Reports a device's volume and mute, now and whenever they change.
final class LevelObserver {
    private static let addresses = [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyMute]
        .map { AudioObjectPropertyAddress($0, scope: kAudioObjectPropertyScopeOutput) }

    private let device: OutputDevice
    private let listener: AudioObjectPropertyListenerBlock

    init(_ device: OutputDevice, onChange: @escaping @Sendable (OutputDevice.Level) -> Void) {
        self.device = device
        listener = { _, _ in device.level.map(onChange) }
        for var address in Self.addresses { AudioObjectAddPropertyListenerBlock(device.id, &address, .main, listener) }
        device.level.map(onChange)
    }

    deinit {
        for var address in Self.addresses { AudioObjectRemovePropertyListenerBlock(device.id, &address, .main, listener) }
    }
}
