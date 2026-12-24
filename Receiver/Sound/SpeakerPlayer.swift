import AVFAudio

/// Plays the MacBook's sound for as long as it exists, then puts this Mac's own volume back.
final class SpeakerPlayer {
    enum Failure: Error { case unsupportedFormat }

    private let engine = AVAudioEngine()
    private let varispeed = AVAudioUnitVarispeed()
    private let buffer = SoundBuffer()
    private let device = OutputDevice.current
    private let ownLevel: OutputDevice.Level?

    init(sampleRate: Double) throws {
        ownLevel = device?.level
        guard 8000...192_000 ~= sampleRate,
              let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)
        else { throw Failure.unsupportedFormat }
        let source = AVAudioSourceNode(format: format) { [buffer] _, _, count, output in
            let channels = UnsafeMutableAudioBufferListPointer(output)
            guard channels.count == 2, let left = channels[0].mData, let right = channels[1].mData else { return noErr }
            buffer.read(
                Int(count), left: left.assumingMemoryBound(to: Float.self), right: right.assumingMemoryBound(to: Float.self)
            )
            return noErr
        }
        engine.attach(source)
        engine.attach(varispeed)
        engine.connect(source, to: varispeed, format: format)
        engine.connect(varispeed, to: engine.mainMixerNode, format: format)
        try engine.start()
    }

    deinit {
        engine.stop()
        device?.level = ownLevel
        Log.session.info("sound stopped after \(self.buffer.gaps) gaps")
    }

    func play(_ sound: Data) {
        varispeed.rate = sound.withUnsafeBytes { buffer.write($0.bindMemory(to: StereoFrame.self)) }
        // The engine stops when the output device changes.
        if !engine.isRunning { try? engine.start() }
    }

    func setLevel(_ level: OutputDevice.Level) {
        guard level.volume.isFinite else { return }
        device?.level = .init(volume: min(max(level.volume, 0), 1), isMuted: level.isMuted)
    }
}
