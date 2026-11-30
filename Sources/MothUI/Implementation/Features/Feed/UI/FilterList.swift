#if os(iOS)
import SwiftUI

// MARK: - List

/// "N entries in selection" caption and a row card with separators after the checkmark
struct FilterList<Row: View>: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Row counters, nil means the summary isn't loaded yet
    let counts: [Int?]

    /// Row by index
    @ViewBuilder let row: (Int) -> Row

    /// Caption and card
    var body: some View {
        let total = self.counts.compactMap { count in return count }.reduce(Int.zero, +)
        let isLoaded = self.counts.contains { count in return count != nil }

        return VStack(
            alignment: HorizontalAlignment.leading,
            spacing: FilterListConstants.spacing
        ) {
            // Before the summary the caption is clear but holds space so the list doesn't jump
            Text(verbatim: FeedText.filterTotal(total))
                .font(self.theme.fonts.caption)
                .foregroundColor(self.theme.colors.secondaryText)
                .padding(.horizontal, FilterListConstants.captionInset)
                .opacity(isLoaded ? FilterListConstants.visible : .zero)

            VStack(alignment: HorizontalAlignment.leading, spacing: .zero) {
                ForEach(self.counts.indices, id: \.self) { index in
                    if index > .zero {
                        Divider()
                            .padding(.leading, FilterRowConstants.separatorInset)
                    }

                    self.row(index)
                }
            }
            .background(self.theme.colors.surface)
            .cornerRadius(FilterListConstants.cornerRadius)
        }
    }
}

// MARK: - Row

/// Filter sheet row: round checkmark, name and counter, entry share bar
struct FilterRow<Title: View>: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Name for VoiceOver
    let label: String

    /// Counter, nil means the summary isn't loaded yet, with no number and an empty bar
    let count: Int?

    /// Largest counter among rows, the share is relative to it
    let maxCount: Int?

    /// Row color for the checkmark and the bar
    let color: Color

    /// Whether the row is selected
    let isSelected: Bool

    /// Tap action
    let action: () -> Void

    /// Row name
    @ViewBuilder let title: () -> Title

    /// Row content
    var body: some View {
        let countText = self.count.map { count in return count.formatted() }
        let spoken = [self.label, countText].compactMap { part in return part }
            .joined(separator: FilterRowConstants.spokenSeparator)

        return Button(action: self.action) {
            HStack(spacing: FilterRowConstants.spacing) {
                self.check

                VStack(
                    alignment: HorizontalAlignment.leading,
                    spacing: FilterRowConstants.trackSpacing
                ) {
                    HStack(alignment: VerticalAlignment.firstTextBaseline) {
                        self.title()

                        Spacer(minLength: FilterRowConstants.spacing)

                        Text(verbatim: countText ?? String())
                            .font(self.theme.fonts.subheadline.monospacedDigit())
                            .foregroundColor(self.theme.colors.secondaryText)
                    }

                    self.track
                }
            }
            .padding(FilterRowConstants.padding)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityElement(children: AccessibilityChildBehavior.ignore)
        .accessibilityLabel(Text(verbatim: spoken))
        .accessibilityAddTraits(
            self.isSelected ? [AccessibilityTraits.isButton, AccessibilityTraits.isSelected]
                : AccessibilityTraits.isButton
        )
    }
}

private extension FilterRow {
    /// Round checkmark filled with the row color or a thin ring
    @ViewBuilder var check: some View {
        let side = FilterRowConstants.checkSide

        if self.isSelected {
            Image(systemName: FilterRowConstants.checkmarkIcon)
                .font(self.theme.fonts.caption.weight(Font.Weight.bold))
                .foregroundColor(Color.white)
                .frame(width: side, height: side)
                .background(self.color, in: Circle())
        } else {
            Circle()
                .strokeBorder(
                    self.theme.colors.secondaryText.opacity(FilterRowConstants.ringOpacity),
                    lineWidth: FilterRowConstants.ringWidth
                )
                .frame(width: side, height: side)
        }
    }

    /// Track with the entry share bar, the bar grows when counters appear
    var track: some View {
        return GeometryReader { proxy in
            ZStack(alignment: Alignment.leading) {
                Capsule()
                    .fill(self.theme.colors.separator)

                Capsule()
                    .fill(self.color)
                    .frame(width: proxy.size.width * self.share)
            }
        }
        .frame(height: FilterRowConstants.trackHeight)
        .animation(
            Animation.easeOut(duration: FilterRowConstants.trackAnimationDuration),
            value: self.share
        )
    }

    /// Row share of the largest counter, at least the minimum, zero without entries or counters
    var share: CGFloat {
        guard let count = self.count, count > .zero, let maxCount = self.maxCount else {
            return .zero
        }

        return max(CGFloat(count) / CGFloat(maxCount), FilterRowConstants.minimumShare)
    }
}

// MARK: - Constants

/// Filter sheet list constants, a generic type can't have its own static stored properties
private enum FilterListConstants {
    /// Spacing between the caption and the card
    static let spacing: CGFloat = 8

    /// Caption inset from the card edges
    static let captionInset: CGFloat = 4

    /// Opacity of the visible caption
    static let visible: Double = 1

    /// Row card corner radius
    static let cornerRadius: CGFloat = 18
}

/// Filter sheet row constants, a generic type can't have its own static stored properties
private enum FilterRowConstants {
    /// Checkmark symbol of a selected row
    static let checkmarkIcon = "checkmark"

    /// Separator between the name and counter for VoiceOver
    static let spokenSeparator = ", "

    /// Round checkmark side length
    static let checkSide: CGFloat = 22

    /// Ring width of an unselected checkmark
    static let ringWidth: CGFloat = 1.5

    /// Unselected checkmark ring opacity relative to the secondary text
    static let ringOpacity = 0.5

    /// Spacing between the checkmark, text and counter
    static let spacing: CGFloat = 12

    /// Spacing between the text line and the bar
    static let trackSpacing: CGFloat = 6

    /// Bar track height
    static let trackHeight: CGFloat = 5

    /// Bar growth duration in seconds
    static let trackAnimationDuration = 0.3

    /// Minimum bar share so the row color stays visible for small counters
    static let minimumShare: CGFloat = 0.03

    /// Row padding
    static let padding = EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)

    /// Separator leading inset past the checkmark
    static let separatorInset: CGFloat = 48
}
#endif
