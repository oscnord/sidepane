import SwiftUI

/// Changes height in small steps, because the menu's window jumps to the end of an ordinary transition.
/// The content only exists while some of it is visible.
struct Unfolding<Content: View>: View, Animatable {
    var fraction: Double
    @ViewBuilder let content: Content

    nonisolated var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    var body: some View {
        if fraction > 0 {
            PartialHeight(fraction: min(fraction, 1)) { content }
                .clipped()
                .opacity(fraction)
                .transition(.identity)
        }
    }
}

private struct PartialHeight: Layout {
    let fraction: Double

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = fullSize(of: subviews, width: proposal.width)
        return CGSize(width: size.width, height: size.height * fraction)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let size = fullSize(of: subviews, width: bounds.width)
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(size))
    }

    private func fullSize(of subviews: Subviews, width: CGFloat?) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: nil)) ?? .zero
    }
}
