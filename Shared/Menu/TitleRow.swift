import SwiftUI

/// The Mac on the other end of the cable, and how it is going.
struct TitleRow<Trailing: View>: View {
    let mark: DisplayMark
    let title: String
    let detail: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            mark
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.semibold)
                Text(detail).font(.callout).foregroundStyle(.quiet)
            }
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
