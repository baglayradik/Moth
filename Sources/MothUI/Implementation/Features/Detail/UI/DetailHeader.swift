#if os(iOS)
import MothCore
import SwiftUI

/// Header card of the entry
struct DetailHeader: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Time zone of entry timestamps
    @Environment(\.mothTimeZone) private var timeZone

    /// Log entry
    let entry: LogEntry

    /// Slow request threshold in seconds
    let slowThreshold: TimeInterval

    /// Header content
    var body: some View {
        let colors = self.theme.colors
        let content = LogRow.Props.make(entry: self.entry, slowThreshold: self.slowThreshold)
        let origin = self.entry.network.map { record in
            return DetailText.origin(of: record.request.url)
        }

        return VStack(
            alignment: .leading,
            spacing: Constants.subtitleSpacing
        ) {
            HStack(
                alignment: VerticalAlignment.firstTextBaseline,
                spacing: Constants.titleSpacing
            ) {
                MaskedText(content.title)
                    .font(self.theme.fonts.headline.weight(Font.Weight.bold))
                    .foregroundColor(colors.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(EnabledTextSelectability.enabled)
                    .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)

                Text(verbatim: TimeFormatter(date: self.entry.date, timeZone: self.timeZone).entry)
                    .font(self.theme.fonts.monospacedCaption)
                    .foregroundColor(colors.secondaryText)
                    .fixedSize()
            }

            HStack(
                alignment: VerticalAlignment.firstTextBaseline,
                spacing: Constants.titleSpacing
            ) {
                CategoryLine(category: content.category, detail: origin, lineLimit: nil)
                    .font(self.theme.fonts.subheadline)

                if let level = content.level {
                    Spacer()

                    LogRow.Badges(items: [level])
                }
            }

            if content.badges.isEmpty == false {
                LogRow.Badges(items: content.badges)
                    .padding(.top, Constants.badgesTopPadding)
            }
        }
        .padding(Constants.padding)
        .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
        .background(colors.surface)
        .mothCategoryStripe(colors.color(for: self.entry.category))
        .clipShape(
            RoundedRectangle(
                cornerRadius: Constants.cornerRadius,
                style: RoundedCornerStyle.continuous
            )
        )
        .accessibilityElement(children: AccessibilityChildBehavior.combine)
    }
}

// MARK: - Constants

private extension DetailHeader {
    enum Constants {
        /// Spacing between the title and the time
        static let titleSpacing: CGFloat = 8

        /// Spacing between the title and the subtitle
        static let subtitleSpacing: CGFloat = 2

        /// Badge offset from the subtitle
        static let badgesTopPadding: CGFloat = 7

        /// Card corner radius
        static let cornerRadius: CGFloat = 18

        /// Card insets, the leading one accounts for the category stripe
        static let padding = EdgeInsets(
            top: 13,
            leading: 15 + CategoryLine.stripeWidth,
            bottom: 13,
            trailing: 15
        )
    }
}
#endif
