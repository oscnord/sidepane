import SwiftUI

/// Frames per second go up and the longest delay goes down. A bar with neither means nothing moved.
struct HistoryBars: View {
    let history: StreamHistory

    private let barWidth = 3.0, spacing = 1.5

    var body: some View {
        Canvas { context, size in
            for (index, bar) in history.bars.enumerated() {
                draw(bar, at: Double(index) * (barWidth + spacing), height: size.height, in: context)
            }
        }
        .frame(width: Double(history.bars.count) * (barWidth + spacing) - spacing, height: 24)
        .help("The last five minutes: frames per second up, longest delay down")
        .accessibilityElement()
        .accessibilityLabel("Longest delay in the last five minutes")
        .accessibilityValue("\(history.worstMilliseconds) milliseconds")
    }

    private func draw(_ bar: StreamHistory.Bar, at x: Double, height: Double, in context: GraphicsContext) {
        let middle = height / 2
        fill(CGRect(x: x, y: 0, width: barWidth, height: height), .primary.opacity(0.1), in: context)
        let frames = length(of: bar.framesPerSecond, full: 60, in: middle)
        fill(CGRect(x: x, y: middle - frames, width: barWidth, height: frames), .accentColor, in: context)
        let delay = length(of: bar.worstMilliseconds, full: 100, in: middle)
        fill(CGRect(x: x, y: middle, width: barWidth, height: delay), .primary.opacity(0.7), in: context)
    }

    private func length(of value: Int, full: Double, in half: Double) -> Double {
        value == 0 ? 0 : max(half * min(Double(value) / full, 1), barWidth / 2)
    }

    private func fill(_ bar: CGRect, _ color: Color, in context: GraphicsContext) {
        context.fill(Path(roundedRect: bar, cornerRadius: barWidth / 2), with: .color(color))
    }
}
