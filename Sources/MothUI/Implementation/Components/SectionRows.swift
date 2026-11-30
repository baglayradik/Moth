#if os(iOS)
import SwiftUI

/// Card rows with a thin divider only between them
struct SectionRows<Item, Row: View>: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Row items in order
    let items: [Item]

    /// Row view for an item
    @ViewBuilder let row: (Item) -> Row

    /// Rows with dividers
    var body: some View {
        return VStack(alignment: HorizontalAlignment.leading, spacing: CGFloat.zero) {
            ForEach(Array(self.items.enumerated()), id: \.offset) { index, item in
                if index > Int.zero {
                    Rectangle()
                        .fill(self.theme.colors.separator)
                        .frame(height: Constants.separatorHeight)
                        // The divider reaches the right edge of the card, as in the design
                        .padding(.trailing, -Constants.trailingOverhang)
                }

                self.row(item)
            }
        }
        // The last row's bottom padding replaces the card's so the gaps do not add up
        .padding(.bottom, -Constants.cardBottomPadding)
    }
}

// MARK: - Constants

private extension SectionRows {
    enum Constants {
        /// Row divider thickness
        static var separatorHeight: CGFloat { return 0.5 }

        /// How far the divider extends past the content on the right, equal to the card inset
        static var trailingOverhang: CGFloat { return 15 }

        /// Card bottom inset that the rows take over
        static var cardBottomPadding: CGFloat { return 12 }
    }
}
#endif
