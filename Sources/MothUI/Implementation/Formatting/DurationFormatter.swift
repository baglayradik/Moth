#if os(iOS)
import Foundation

/// Request duration formatter
struct DurationFormatter {
    /// Duration in seconds
    private let duration: TimeInterval

    /// Language and number format, nil means the app language and the device region
    private let locale: Locale?

    /// Creates a duration formatter
    init(duration: TimeInterval, locale: Locale? = nil) {
        self.duration = duration
        self.locale = locale
    }

    /// Milliseconds below a second, then seconds, unit picked after rounding: `80 ms`, `1.50 s`
    var short: String {
        let milliseconds = (self.duration * Constants.millisecondsInSecond).rounded()

        guard milliseconds < Constants.millisecondsInSecond else {
            return String(
                format: self.text(Constants.secondsKey),
                locale: self.numbers,
                self.duration
            )
        }

        return String(
            format: self.text(Constants.millisecondsKey),
            locale: self.numbers,
            Int(milliseconds)
        )
    }
}

// MARK: - Long periods

extension DurationFormatter {
    /// Period in hours, minutes and seconds, at most two units: `45 sec`, `1 hr, 20 min`
    var span: String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar(identifier: Calendar.Identifier.gregorian)
        calendar.locale = self.locale ?? Strings.locale
        formatter.calendar = calendar
        formatter.unitsStyle = DateComponentsFormatter.UnitsStyle.short
        formatter.allowedUnits = [
            NSCalendar.Unit.day,
            NSCalendar.Unit.hour,
            NSCalendar.Unit.minute,
            NSCalendar.Unit.second
        ]
        formatter.maximumUnitCount = Constants.spanUnitCount

        return formatter.string(from: self.duration) ?? String()
    }

    /// Period in full words in days and hours, at most two units: `7 days`, `1 day, 12 hours`
    var full: String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar(identifier: Calendar.Identifier.gregorian)
        calendar.locale = self.locale ?? Strings.locale
        formatter.calendar = calendar
        formatter.unitsStyle = DateComponentsFormatter.UnitsStyle.full
        formatter.allowedUnits = [NSCalendar.Unit.day, NSCalendar.Unit.hour, NSCalendar.Unit.minute]
        formatter.maximumUnitCount = Constants.spanUnitCount

        return formatter.string(from: self.duration) ?? String()
    }
}

// MARK: - Helpers

private extension DurationFormatter {
    /// Number format: the formatter's locale or the current one
    var numbers: Locale {
        return self.locale ?? Locale.current
    }

    /// String in the formatter's language
    func text(_ key: String) -> String {
        guard let locale = self.locale else {
            return Strings.text(key)
        }

        return Strings.text(key, locale: locale)
    }
}

// MARK: - Constants

private extension DurationFormatter {
    enum Constants {
        /// Milliseconds in a second
        static let millisecondsInSecond = 1000.0

        /// Milliseconds format key
        static let millisecondsKey = "duration.milliseconds"

        /// Seconds format key
        static let secondsKey = "duration.seconds"

        /// How many time units a long period shows
        static let spanUnitCount = 2
    }
}
#endif
