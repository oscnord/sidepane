import SwiftUI

/// The panes of the app icon. While connecting they take turns being the bright one.
struct DisplayMark: View {
    let isShowing: Bool
    let isConnecting: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        mark
            .foregroundStyle(isShowing ? .white : .quiet)
            .frame(width: 17, height: 17)
            .frame(width: 32, height: 32)
            .background(isShowing ? Color.accentColor : .primary.opacity(0.12), in: .circle)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var mark: some View {
        if isConnecting, !reduceMotion {
            PhaseAnimator([true, false]) { isLeftBright in
                panes(left: isLeftBright ? 1 : 0.4, right: isLeftBright ? 0.4 : 1)
            } animation: { _ in
                .easeInOut(duration: 0.6)
            }
        } else {
            panes(left: 1, right: isShowing ? 1 : 0.4)
        }
    }

    private func panes(left: Double, right: Double) -> some View {
        ZStack {
            Pane(isLeft: true).opacity(left)
            Pane(isLeft: false).opacity(right)
        }
    }
}
