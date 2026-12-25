import CoreAudio
import Foundation

/// Lets other apps choose the iMac's microphone until it is hidden. Needs the driver in `Microphone/`.
final class MicrophoneFeed: @unchecked Sendable {
    private static let id = "io.github.oscnord.sidepane.microphone"

    private let feed: OutputDevice
    private let queue = DispatchQueue(label: "microphone")
    private var microphone: AudioObjectID?
    private var isInUse = false
    private var player: SoundPlayer?
    private var onUse: (@Sendable (Bool) -> Void)?

    /// Nil if the driver isn't installed.
    init?() {
        guard let feed = OutputDevice(uid: "\(Self.id).feed") else { return nil }
        self.feed = feed
        var address = AudioObjectPropertyAddress(kAudioHardwarePropertyDevices, scope: kAudioObjectPropertyScopeGlobal)
        // Swift can't remove a listener block again, so these must not keep anything alive.
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, queue) { [weak self] _, _ in
            self?.findMicrophone()
        }
        showMicrophone(true)
        queue.async { [weak self] in self?.findMicrophone() }
    }

    func hide() {
        showMicrophone(false)
    }

    /// Tells when an app starts or stops listening, and at once if one already is.
    func connect(onUse: (@Sendable (Bool) -> Void)?) {
        queue.async { [self] in
            self.onUse = onUse
            if isInUse { onUse?(true) }
        }
    }

    func play(_ sound: Data, sampleRate: Double) {
        queue.async { [self] in
            guard isInUse, sound.count.isMultiple(of: MemoryLayout<StereoFrame>.stride) else { return }
            do {
                if player?.sampleRate != sampleRate { player = try SoundPlayer(sampleRate: sampleRate, device: feed) }
                player?.play(sound)
            } catch {
                Log.error("can't pass on the microphone: \(error)")
                onUse?(false)
            }
        }
    }

    /// Sets `SHOW_MICROPHONE` in the driver.
    private func showMicrophone(_ isShown: Bool) {
        let show = AudioObjectPropertySelector(0x7368_6F77)
        let value: CFBoolean = isShown ? kCFBooleanTrue : kCFBooleanFalse
        feed.id.write(Unmanaged.passUnretained(value), to: show, scope: kAudioObjectPropertyScopeGlobal)
    }

    private func findMicrophone() {
        let found = OutputDevice(uid: Self.id)?.id
        guard found != microphone else { return }
        microphone = found
        var address = AudioObjectPropertyAddress(kAudioDevicePropertyDeviceIsRunningSomewhere, scope: kAudioObjectPropertyScopeGlobal)
        found.map { _ = AudioObjectAddPropertyListenerBlock($0, &address, queue) { [weak self] _, _ in self?.update() } }
        update()
    }

    private func update() {
        let isInUse = microphone?.read(kAudioDevicePropertyDeviceIsRunningSomewhere, default: UInt32(0)) == 1
        guard isInUse != self.isInUse else { return }
        self.isInUse = isInUse
        player = nil
        Log.info(isInUse ? "microphone in use" : "microphone no longer in use")
        onUse?(isInUse)
    }
}
