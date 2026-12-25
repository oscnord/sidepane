import SwiftUI

struct MenuFooter: View {
    let controller: SessionController
    @Binding var showsSettings: Bool

    var body: some View {
        HStack {
            Text(text)
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.quiet)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if controller.isShowing { HistoryBars(history: controller.history) }
            Button("Settings", systemImage: "gearshape") { showsSettings.toggle() }
                .buttonStyle(GearStyle(isOn: showsSettings))
                .accessibilityValue(showsSettings ? "Open" : "Closed")
                .padding(.trailing, -6)
        }
        .padding(.horizontal, 16)
        .frame(height: 38)
    }

    /// Empty while connected and nothing moves.
    private var text: String {
        guard controller.isShowing else { return "Sidepane" }
        return controller.stats.map { "\($0.framesPerSecond) fps · \($0.milliseconds) ms" } ?? ""
    }
}

private struct GearStyle: ButtonStyle {
    let isOn: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: 14))
            .foregroundStyle(isOn ? Color.primary : .quiet)
            .frame(width: 26, height: 26)
            .background(.primary.opacity(isOn || configuration.isPressed ? 0.14 : 0), in: .circle)
            .contentShape(.circle)
    }
}
