#if os(iOS)
import MothCore
import SwiftUI

extension LogRow {
    /// Card badge row shared by the feed row and the entry header
    struct Badges: View {
        /// Theme from the environment
        @Environment(\.mothTheme) private var theme

        /// Badges in order
        let items: [LogRow.Badges.Item]

        /// Badges in a row
        var body: some View {
            return HStack(spacing: Constants.spacing) {
                ForEach(Array(self.items.enumerated()), id: \.offset) { _, badge in
                    Badge(
                        badge.text,
                        color: self.color(for: badge.tone),
                        monospaced: badge.monospaced
                    )
                }
            }
        }
    }
}

// MARK: - Badge data

extension LogRow.Badges {
    /// Badge tone, the view turns it into a theme color
    enum Tone: Equatable {
        /// Gray
        case neutral

        /// Success
        case success

        /// Warning
        case warning

        /// Error
        case error

        /// Entry level, the color comes from the theme level colors
        case level(LogLevel)
    }

    /// Row badge: text, tone and font
    struct Item: Equatable {
        /// Badge text
        let text: String

        /// Badge tone
        let tone: Tone

        /// Whether the text uses a monospaced font
        let monospaced: Bool
    }
}

// MARK: - Colors

private extension LogRow.Badges {
    /// Theme color for a badge tone, gray (nil) for the neutral one
    func color(for tone: LogRow.Badges.Tone) -> Color? {
        switch tone {
        case .neutral:
            return nil

        case .success:
            return self.theme.colors.success

        case .warning:
            return self.theme.colors.levels.warning

        case .error:
            return self.theme.colors.levels.error

        case let .level(level):
            return self.theme.colors.levels.color(for: level)
        }
    }
}

// MARK: - Constants

private extension LogRow.Badges {
    enum Constants {
        /// Spacing between badges
        static let spacing: CGFloat = 5
    }
}
#endif
