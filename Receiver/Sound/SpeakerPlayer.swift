import Foundation

/// Plays the MacBook's sound for as long as it exists, then puts this Mac's own volume back.
final class SpeakerPlayer {
    private let player: SoundPlayer
    private let device = OutputDevice.current
    private let ownLevel: OutputDevice.Level?
    private var knownGaps = 0

    init(sampleRate: Double) throws {
        ownLevel = device?.level
        player = try SoundPlayer(sampleRate: sampleRate)
    }

    deinit {
        device?.level = ownLevel
        Log.info("sound stopped after \(player.gaps) gaps")
    }

    func play(_ sound: Data) {
        player.play(sound)
        guard player.gaps > knownGaps else { return }
        knownGaps = player.gaps
        Log.debug("sound was interrupted")
    }

    func setLevel(_ level: OutputDevice.Level) {
        guard level.volume.isFinite else { return }
        device?.level = .init(volume: min(max(level.volume, 0), 1), isMuted: level.isMuted)
    }
}
