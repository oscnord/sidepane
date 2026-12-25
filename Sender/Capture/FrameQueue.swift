import CoreMedia
import Foundation

struct CapturedFrame: @unchecked Sendable {
    let sample: CMSampleBuffer
    let time: ContinuousClock.Instant
    var changed: BlockRect
}

/// Holds only the newest frame, together with everything that changed since the last one sent.
final class FrameQueue: @unchecked Sendable {
    private static let inFlightLimit = 2

    private let condition = NSCondition()
    private var waiting: CapturedFrame?
    private var inFlight: [UInt32: ContinuousClock.Instant] = [:]
    private var lastTag: UInt32 = 0
    private var skipped = 0
    private var isClosed = false

    func offer(_ frame: CapturedFrame) {
        locked {
            guard !isClosed else { return }
            var frame = frame
            if let older = waiting {
                frame.changed = frame.changed.union(older.changed)
                skipped += 1
            }
            waiting = frame
        }
    }

    /// How many frames were replaced by a newer one since the last call.
    func takeSkipped() -> Int {
        locked {
            defer { skipped = 0 }
            return skipped
        }
    }

    /// Waits for a frame and for room to send it. Nil once closed.
    func next() -> (tag: UInt32, frame: CapturedFrame)? {
        condition.lock()
        defer { condition.unlock() }
        while !isClosed {
            guard inFlight.count < Self.inFlightLimit, let frame = waiting else {
                condition.wait()
                continue
            }
            waiting = nil
            lastTag &+= 1
            inFlight[lastTag] = frame.time
            return (lastTag, frame)
        }
        return nil
    }

    /// Returns when the finished frame was captured.
    func finish(_ tag: UInt32) -> ContinuousClock.Instant? {
        locked { inFlight.removeValue(forKey: tag) }
    }

    func close() {
        locked {
            isClosed = true
            waiting = nil
        }
    }

    private func locked<Result>(_ body: () -> Result) -> Result {
        condition.lock()
        defer {
            condition.broadcast()
            condition.unlock()
        }
        return body()
    }
}
