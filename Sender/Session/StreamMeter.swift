import Foundation
import os

struct StreamStats: Sendable, CustomStringConvertible {
    let framesPerSecond: Int
    let milliseconds: Int
    let worstMilliseconds: Int
    let skipped: Int

    /// Nothing changed on the display.
    var isIdle: Bool { framesPerSecond == 0 && skipped == 0 }

    var description: String {
        "\(framesPerSecond) fps, \(milliseconds) ms, worst \(worstMilliseconds) ms, \(skipped) skipped"
    }
}

final class StreamMeter: Sendable {
    private let delays = OSAllocatedUnfairLock(initialState: [Duration]())

    func record(_ delay: Duration) {
        delays.withLock { $0.append(delay) }
    }

    func take(skipped: Int) -> StreamStats {
        let delays = delays.withLock { delays in
            defer { delays = [] }
            return delays
        }
        let sorted = delays.sorted()
        let median = sorted.isEmpty ? .zero : sorted[sorted.count / 2]
        return StreamStats(
            framesPerSecond: sorted.count, milliseconds: median.milliseconds,
            worstMilliseconds: (sorted.last ?? .zero).milliseconds, skipped: skipped
        )
    }
}

private extension Duration {
    var milliseconds: Int { Int((self / .milliseconds(1)).rounded()) }
}
