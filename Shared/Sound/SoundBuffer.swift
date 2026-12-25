import os

typealias StereoFrame = SIMD2<Float>

/// Evens out the gaps between packets. One thread writes and the sound card reads.
final class SoundBuffer: @unchecked Sendable {
    /// 38 ms at 48 kHz: one packet, one read by the sound card and enough for a hiccup of about 15 ms.
    private static let target = 1800
    private static let limit = target * 4
    private static let capacity = 1 << 14

    private let lock = OSAllocatedUnfairLock()
    private let frames = UnsafeMutableBufferPointer<StereoFrame>.allocate(capacity: capacity)
    private var written = 0
    private var read = 0
    private var isPlaying = false
    private var averageFill = Float(target)
    private var gapCount = 0

    /// How often the sound was interrupted because nothing had arrived.
    var gaps: Int { lock.withLock { gapCount } }

    init() {
        frames.initialize(repeating: .zero)
    }

    deinit {
        frames.deallocate()
    }

    /// Returns the playback rate that keeps the buffer at its target, because the two Macs' clocks differ slightly.
    func write(_ sound: UnsafeBufferPointer<StereoFrame>) -> Float {
        lock.withLockUnchecked {
            for frame in sound {
                frames[written % Self.capacity] = frame
                written += 1
            }
            if written - read > Self.limit { read = written - Self.target }
            if !isPlaying, written - read >= Self.target {
                isPlaying = true
                averageFill = Float(Self.target)
            }
            averageFill += (Float(written - read) - averageFill) / 64
            return 1 + min(max((averageFill - Float(Self.target)) * 4e-6, -0.005), 0.005)
        }
    }

    func read(_ count: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        lock.withLockUnchecked {
            if isPlaying, written - read < count {
                isPlaying = false
                gapCount += 1
            }
            for index in 0..<count {
                let frame = isPlaying ? frames[(read + index) % Self.capacity] : .zero
                left[index] = frame.x
                right[index] = frame.y
            }
            if isPlaying { read += count }
        }
    }
}
