import AudioToolbox
import CoreAudio
import Foundation

/// Reports a device's volume and mute, now and whenever they change.
final class LevelObserver {
    private static let addresses = [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyMute]
        .map { AudioObjectPropertyAddress($0, scope: kAudioObjectPropertyScopeOutput) }

    private let device: OutputDevice
    private let onChange: @Sendable (OutputDevice.Level) -> Void

    init(_ device: OutputDevice, onChange: @escaping @Sendable (OutputDevice.Level) -> Void) {
        self.device = device
        self.onChange = onChange
        // Swift can't remove a listener block again, so it must not keep anything alive.
        for var address in Self.addresses {
            AudioObjectAddPropertyListenerBlock(device.id, &address, .main) { [weak self] _, _ in self?.report() }
        }
        report()
    }

    private func report() {
        device.level.map(onChange)
    }
}
