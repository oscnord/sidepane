import Foundation
import os

struct StreamStats: Equatable, Sendable {
    let framesPerSecond: Int
    let milliseconds: Int
}

final class StreamMeter: Sendable {
    private let delays = OSAllocatedUnfairLock(initialState: [Duration]())

    func record(_ delay: Duration) {
        delays.withLock { $0.append(delay) }
    }

    /// Stats since the last call, or nil when nothing changed on the display.
    func take() -> StreamStats? {
        let delays = delays.withLock { delays in
            defer { delays = [] }
            return delays
        }
        guard !delays.isEmpty else { return nil }
        let median = delays.sorted()[delays.count / 2]
        return StreamStats(framesPerSecond: delays.count, milliseconds: Int((median / .milliseconds(1)).rounded()))
    }
}
