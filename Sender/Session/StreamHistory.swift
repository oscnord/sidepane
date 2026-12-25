/// The last five minutes, with a bar for every ten seconds.
struct StreamHistory {
    struct Bar {
        var framesPerSecond = 0
        var worstMilliseconds = 0
    }

    private static let barLength = Duration.seconds(10)

    private(set) var bars = [Bar](repeating: Bar(), count: 30)
    private var newestStart = ContinuousClock.now

    var worstMilliseconds: Int { bars.map(\.worstMilliseconds).max() ?? 0 }

    mutating func add(_ stats: StreamStats) {
        updateNewest {
            $0.framesPerSecond = max($0.framesPerSecond, stats.framesPerSecond)
            $0.worstMilliseconds = max($0.worstMilliseconds, stats.worstMilliseconds)
        }
    }

    /// No picture arrives then to measure, and an empty bar would look like nothing moved.
    mutating func addInterruption() {
        updateNewest { $0.worstMilliseconds = max($0.worstMilliseconds, 1000) }
    }

    private mutating func updateNewest(_ change: (inout Bar) -> Void) {
        let passed = Int(newestStart.duration(to: .now) / Self.barLength)
        newestStart += Self.barLength * passed
        bars = (bars + repeatElement(Bar(), count: min(passed, bars.count))).suffix(bars.count)
        change(&bars[bars.count - 1])
    }
}
