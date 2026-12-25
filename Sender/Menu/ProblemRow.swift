import SwiftUI

/// Lines up with the row labels. When nothing works without it, the button is the one to press.
struct ProblemRow: View {
    let problem: Problem
    let isBlocking: Bool
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .frame(width: 32)
                .opacity(isBlocking ? 1 : 0)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(problem.text).font(.callout).fixedSize(horizontal: false, vertical: true)
                if let settings = problem.settings {
                    Button("Open System Settings") { openURL(settings) }.glassButton(isProminent: isBlocking)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .padding(.bottom, isBlocking ? 14 : 8)
    }
}

private extension View {
    @ViewBuilder
    func glassButton(isProminent: Bool) -> some View {
        if #available(macOS 26, *), isProminent {
            buttonStyle(.glassProminent).buttonBorderShape(.capsule)
        } else if #available(macOS 26, *) {
            buttonStyle(.glass).buttonBorderShape(.capsule)
        } else if isProminent {
            buttonStyle(.borderedProminent)
        } else {
            buttonStyle(.bordered)
        }
    }
}
