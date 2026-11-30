#if os(iOS)
import Foundation
import MothCore

/// Feed texts with numbers
enum FeedText {
    /// Link button in the banner text
    enum Link: String {
        /// Current launch errors
        case errors = "moth-banner:errors"

        /// Current launch slow requests
        case slow = "moth-banner:slow"

        /// Link from a URL in the text, nil if the URL isn't from the banner
        init?(url: URL) {
            self.init(rawValue: url.absoluteString)
        }
    }

    /// Banner text with number links, zero-count parts omitted, nil locale means the system one
    nonisolated static func banner(
        errors: Int,
        slow: Int,
        locale: Locale? = nil
    ) -> AttributedString {
        var parts: [AttributedString] = []

        if errors > .zero {
            parts.append(
                FeedText.link(
                    FeedText.format(Constants.errorsKey, errors, locale: locale),
                    to: Link.errors
                )
            )
        }

        if slow > .zero {
            parts.append(
                FeedText.link(
                    FeedText.format(Constants.slowKey, slow, locale: locale),
                    to: Link.slow
                )
            )
        }

        let conjunction = AttributedString(
            Constants.space + FeedText.text(Constants.andKey, locale: locale) + Constants.space
        )
        var text = AttributedString(FeedText.text(Constants.prefixKey, locale: locale))

        for (index, part) in parts.enumerated() {
            text += index == .zero ? AttributedString(Constants.space) : conjunction
            text += part
        }

        return text
    }

    /// New entries pill text with an arrow and an inflected number
    nonisolated static func pending(_ count: Int, locale: Locale? = nil) -> String {
        return FeedText.format(Constants.pendingKey, count, locale: locale)
    }

    /// Filter sheet list caption: inflected number of entries in the selection
    nonisolated static func filterTotal(_ count: Int, locale: Locale? = nil) -> String {
        return FeedText.format(Constants.filterTotalKey, count, locale: locale)
    }
}

// MARK: - Filter chips

extension FeedText {
    /// Level chip: "Level: all" or the selected levels from most to least severe
    nonisolated static func levelChip(_ levels: Set<LogLevel>, locale: Locale? = nil) -> String {
        let selected = LogLevel.allCases.reversed().filter { level in
            return levels.contains(level)
        }
        let value = selected.isEmpty
            ? FeedText.text(Constants.anyLevelKey, locale: locale)
            : selected.map { level in return LevelFormatter(level: level, locale: locale).title }
                .joined(separator: Constants.listSeparator)

        return String(format: FeedText.text(Constants.levelKey, locale: locale), value)
    }

    /// Category chip: "Category" or "Category: selected" in the sheet list order
    nonisolated static func categoryChip(
        _ categories: Set<LogCategory>,
        choices: [LogCategory],
        locale: Locale? = nil
    ) -> String {
        let selected = choices.filter { category in return categories.contains(category) }

        guard selected.isEmpty == false else {
            return FeedText.text(Constants.categoryKey, locale: locale)
        }

        let value = selected.map { category in return category.rawValue }
            .joined(separator: Constants.listSeparator)

        return String(format: FeedText.text(Constants.categoryValueKey, locale: locale), value)
    }
}

// MARK: - Helpers

private extension FeedText {
    /// Text part with a link button
    nonisolated static func link(_ text: String, to link: Link) -> AttributedString {
        var part = AttributedString(text)
        part.link = URL(string: link.rawValue)

        return part
    }

    /// String with a number following the plural rules of the locale's language
    nonisolated static func format(_ key: String, _ count: Int, locale: Locale?) -> String {
        return String(
            format: FeedText.text(key, locale: locale),
            locale: locale ?? Locale.current,
            count
        )
    }

    /// String in the locale's language, nil means the system language
    nonisolated static func text(_ key: String, locale: Locale?) -> String {
        return locale.map { locale in
            return Strings.text(key, locale: locale)
        } ?? Strings.text(key)
    }
}

// MARK: - Constants

private extension FeedText {
    enum Constants {
        /// Banner opening key
        static let prefixKey = "feed.banner.prefix"

        /// Conjunction key between banner parts
        static let andKey = "feed.banner.and"

        /// Error count key, inflected
        static let errorsKey = "feed.banner.errors"

        /// Slow request count key, inflected
        static let slowKey = "feed.banner.slow"

        /// New entries pill key, inflected
        static let pendingKey = "feed.pending"

        /// Filter sheet caption key, inflected
        static let filterTotalKey = "feed.filter.total"

        /// Level chip key with a selected value
        static let levelKey = "feed.level"

        /// "All" value key in the level chip
        static let anyLevelKey = "feed.level.any"

        /// Category chip key without a selection
        static let categoryKey = "feed.category"

        /// Category chip key with selections
        static let categoryValueKey = "feed.category.value"

        /// Separator between selected values in a chip
        static let listSeparator = ", "

        /// Space between words
        static let space = " "
    }
}
#endif
