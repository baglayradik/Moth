#if os(iOS)
import Foundation

/// MothUI texts in the app language
enum Strings {
    /// Returns the string for the key in the app language
    static func text(_ key: String) -> String {
        return Strings.bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    /// Returns the string in the locale language, English when there is no translation
    /// - parameter locale: Locale, nil for the app language
    static func text(_ key: String, locale: Locale?) -> String {
        guard let locale = locale else {
            return Strings.text(key)
        }

        let preferences = locale.languageCode.map { code in return [code] } ?? []

        return Strings.bundle(for: preferences).localizedString(forKey: key, value: nil, table: nil)
    }

    /// Bundle of the translation closest to the given languages, English when none matches
    static func bundle(for preferences: [String]) -> Bundle {
        let language = Bundle.preferredLocalizations(
            from: Bundle.module.localizations,
            forPreferences: preferences
        ).first

        guard
            let language,
            let path = Bundle.module.path(forResource: language, ofType: Constants.lprojExtension),
            let bundle = Bundle(path: path)
        else {
            return Bundle.module
        }

        return bundle
    }
}

// MARK: - App Language

extension Strings {
    /// Language of MothUI texts
    static let locale = Locale(
        identifier: Bundle.preferredLocalizations(
            from: Bundle.module.localizations,
            forPreferences: Bundle.main.preferredLocalizations
        ).first ?? Constants.fallbackLanguage
    )
}

private extension Strings {
    /// Translation in the language the app chose, not the device
    static let bundle = Strings.bundle(for: Bundle.main.preferredLocalizations)
}

// MARK: - Constants

private extension Strings {
    enum Constants {
        /// Extension of a translation folder
        static let lprojExtension = "lproj"

        /// Language used when there is no translation for the app language
        static let fallbackLanguage = "en"
    }
}
#endif
