#if os(iOS)
import MothCore
import SwiftUI

/// Card subtitle
struct CategoryLine: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Entry category
    let category: LogCategory

    /// Text after the category
    let detail: String?

    /// Number of lines of the text after the category
    let lineLimit: Int?

    /// Category and the text after it on one line, aligned by baseline
    var body: some View {
        return HStack(alignment: VerticalAlignment.firstTextBaseline, spacing: 0) {
            Text(verbatim: self.category.rawValue)
                .fontWeight(Font.Weight.semibold)
                .foregroundColor(self.theme.colors.color(for: self.category))
                .lineLimit(Constants.categoryLineLimit)
                .layoutPriority(1)

            if let detail = self.detail {
                Text(verbatim: Constants.separator + detail)
                    .foregroundColor(self.theme.colors.secondaryText)
                    .lineLimit(self.lineLimit)
                    .truncationMode(Text.TruncationMode.tail)
                    .fixedSize(horizontal: false, vertical: self.lineLimit == nil)
            }
        }
    }
}

// MARK: - Constants

private extension CategoryLine {
    enum Constants {
        /// The category always takes one line
        static let categoryLineLimit = 1

        /// Separator between the category and the text after it
        static let separator = " · "
    }
}
#endif
