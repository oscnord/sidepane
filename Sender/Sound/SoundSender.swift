import CoreAudio
import Foundation

/// Plays this Mac's sound on the iMac for as long as it exists. Headphones keep working as usual.
final class SoundSender {
    private let tap: SpeakerTap
    private let level: LevelObserver
    private let control: ControlChannel

    /// Runs off the main thread, because Core Audio can take seconds right after this Mac wakes up.
    init(connection: Connection, control: ControlChannel) async throws {
        guard let speakers = OutputDevice(uid: OutputDevice.builtInSpeakers) else { throw DeviceCycle.Failure.unavailable }
        // Core Audio leaves out sound if it has to wait for the connection.
        let queue = DispatchQueue(label: "sound sender", qos: .userInteractive)
        tap = try SpeakerTap { sound in
            let sound = Data(sound)
            queue.async { try? sound.withUnsafeBytes { try connection.send(.sound, payload: $0) } }
        }
        control.startSound(sampleRate: tap.sampleRate)
        level = LevelObserver(speakers) { control.setLevel($0) }
        self.control = control
    }

    deinit {
        control.stopSound()
    }
}
