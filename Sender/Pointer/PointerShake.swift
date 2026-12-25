import Foundation

/// Notices when the pointer is shaken from side to side. macOS makes it bigger then, but only on real displays.
struct PointerShake {
    private static let isWanted = !UserDefaults.standard.bool(forKey: "CGDisableCursorLocationMagnification")
    private static let shortestStroke: CGFloat = 150
    private static let strokes = 4

    private var turns: [Date] = []
    private var turningPoint: CGFloat = 0
    private var lastX: CGFloat = 0
    private var isGoingRight = false

    /// Stays true for a moment after the last stroke.
    var isActive: Bool {
        guard Self.isWanted, turns.count == Self.strokes else { return false }
        return turns[Self.strokes - 1].timeIntervalSince(turns[0]) < 0.8 && -turns[Self.strokes - 1].timeIntervalSinceNow < 0.5
    }

    mutating func move(to x: CGFloat) {
        defer { lastX = x }
        guard x != lastX, (x > lastX) != isGoingRight else { return }
        isGoingRight.toggle()
        let isStroke = abs(lastX - turningPoint) > Self.shortestStroke
        turningPoint = lastX
        turns = isStroke ? (turns + [.now]).suffix(Self.strokes) : []
    }
}
