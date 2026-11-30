#if os(iOS)
import Foundation
import MothCore

/// Formatter of the entry level in the app language or the given locale
struct LevelFormatter {
    /// Entry level
    private let level: LogLevel

    /// Language locale, nil means the app language
    private let locale: Locale?

    /// Creates a level formatter
    init(level: LogLevel, locale: Locale? = nil) {
        self.level = level
        self.locale = locale
    }

    /// Level name: `Error`, `Warning`, `Info`, `Debug`
    var title: String {
        switch self.level {
        case .debug:
            return Strings.text(Constants.debugKey, locale: self.locale)

        case .info:
            return Strings.text(Constants.infoKey, locale: self.locale)

        case .warning:
            return Strings.text(Constants.warningKey, locale: self.locale)

        case .error:
            return Strings.text(Constants.errorKey, locale: self.locale)
        }
    }
}

// MARK: - Constants

private extension LevelFormatter {
    enum Constants {
        /// Key of the debug level name
        static let debugKey = "level.debug"

        /// Key of the info level name
        static let infoKey = "level.info"

        /// Key of the warning level name
        static let warningKey = "level.warning"

        /// Key of the error level name
        static let errorKey = "level.error"
    }
}
#endif
