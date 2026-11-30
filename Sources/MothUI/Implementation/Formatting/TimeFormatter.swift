#if os(iOS)
import Foundation

/// Formatter of entry times and strip labels in the given time zone
@MainActor
struct TimeFormatter {
    /// Date to format
    private let date: Date

    /// Time zone in which the time is shown
    private let timeZone: TimeZone

    /// Creates a time formatter
    init(date: Date, timeZone: TimeZone) {
        self.date = date
        self.timeZone = timeZone
    }

    /// Entry time with milliseconds in a fixed format: `20:59:19.456`
    var entry: String {
        return self.format(.entry)
    }

    /// Time only, per device settings: `20:59:19`
    var time: String {
        return self.format(.time)
    }

    /// Date and time per device settings: `28.11.2026, 20:59:19`
    var dateTime: String {
        return self.format(.dateTime)
    }

    /// Date and time without seconds per device settings: `28.11.2026, 20:59`
    var dateShortTime: String {
        return self.format(.dateShortTime)
    }

    /// Date only, per device settings: `28.11.2026`
    var day: String {
        return self.format(.day)
    }
}

// MARK: - FormatStyle

extension TimeFormatter {
    enum FormatStyle: Hashable {
        /// Entry time with milliseconds: `20:59:19.456`
        case entry

        /// Time only: `20:59:19`
        case time

        /// Date and time: `28.11.2026, 20:59:19`
        case dateTime

        /// Date and time without seconds: `28.11.2026, 20:59`
        case dateShortTime

        /// Date only: `28.11.2026`
        case day
    }
}

// MARK: - Helpers

private extension TimeFormatter {
    /// Cache key of a formatter: style and time zone
    struct Key: Hashable {
        /// Formatting style
        let formatStyle: FormatStyle

        /// Time zone
        let timeZone: TimeZone
    }

    /// Formatters by style and time zone, created once since creating them is expensive
    static var formatters: [Key: DateFormatter] = [:]

    /// Formats the date in the given style
    func format(_ formatStyle: FormatStyle) -> String {
        let key = Key(formatStyle: formatStyle, timeZone: self.timeZone)

        if let formatter = TimeFormatter.formatters[key] {
            return formatter.string(from: self.date)
        }

        let formatter = TimeFormatter.makeFormatter(formatStyle)
        formatter.timeZone = self.timeZone
        TimeFormatter.formatters[key] = formatter

        return formatter.string(from: self.date)
    }

    /// New formatter of the style in the device time zone
    static func makeFormatter(_ formatStyle: FormatStyle) -> DateFormatter {
        let formatter = DateFormatter()

        switch formatStyle {
        case .entry:
            formatter.locale = Locale(identifier: Constants.posixLocale)
            formatter.dateFormat = Constants.entryFormat

        case .time:
            formatter.dateStyle = DateFormatter.Style.none
            formatter.timeStyle = DateFormatter.Style.medium

        case .dateTime:
            formatter.dateStyle = DateFormatter.Style.short
            formatter.timeStyle = DateFormatter.Style.medium

        case .dateShortTime:
            formatter.dateStyle = DateFormatter.Style.short
            formatter.timeStyle = DateFormatter.Style.short

        case .day:
            formatter.dateStyle = DateFormatter.Style.short
            formatter.timeStyle = DateFormatter.Style.none
        }

        return formatter
    }
}

// MARK: - Constants

private extension TimeFormatter {
    enum Constants {
        /// Fixed locale so the format does not depend on settings
        static let posixLocale = "en_US_POSIX"

        /// Entry time format
        static let entryFormat = "HH:mm:ss.SSS"
    }
}
#endif
