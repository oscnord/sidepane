import AVFAudio

/// Plays sound that arrives over the cable.
final class SoundPlayer {
    enum Failure: Error { case unsupportedFormat }

    let sampleRate: Double

    private let engine = AVAudioEngine()
    private let varispeed = AVAudioUnitVarispeed()
    private let buffer = SoundBuffer()
    private var cycle: DeviceCycle?

    /// How often the sound was interrupted because nothing had arrived.
    var gaps: Int { buffer.gaps }

    /// Plays on the current output device if `device` is nil.
    init(sampleRate: Double, device: OutputDevice? = nil) throws {
        self.sampleRate = sampleRate
        guard 8000...192_000 ~= sampleRate,
              let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)
        else { throw Failure.unsupportedFormat }
        if let device { try engine.renderOnDemand(for: device) }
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
        if let device { cycle = try engine.play(on: device) }
    }

    deinit {
        cycle?.stop()
        engine.stop()
    }

    func play(_ sound: Data) {
        varispeed.rate = sound.withUnsafeBytes { buffer.write($0.bindMemory(to: StereoFrame.self)) }
        // The engine stops when the output device changes.
        if !engine.isRunning { try? engine.start() }
    }
}

/// An engine that is told to use another device now and then stops by itself, so it only prepares the sound here.
private extension AVAudioEngine {
    func renderOnDemand(for device: OutputDevice) throws {
        guard let sampleRate = device.id.read(kAudioDevicePropertyNominalSampleRate, default: 0.0),
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 2, interleaved: true)
        else { throw SoundPlayer.Failure.unsupportedFormat }
        try enableManualRenderingMode(.realtime, format: format, maximumFrameCount: 4096)
    }

    func play(on device: OutputDevice) throws -> DeviceCycle {
        nonisolated(unsafe) let render = manualRenderingBlock
        let frameSize = UInt32(MemoryLayout<StereoFrame>.stride)
        return try DeviceCycle(device.id) { _, output in _ = render(output.pointee.mBuffers.mDataByteSize / frameSize, output, nil) }
    }
}
