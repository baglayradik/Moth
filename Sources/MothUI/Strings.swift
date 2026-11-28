#if os(iOS)
import Foundation

/// Тексты MothUI на языке приложения
enum Strings {
    /// Возвращает строку по ключу на языке приложения
    static func text(_ key: String) -> String {
        return Strings.bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    /// Возвращает строку на языке заданной локали, без перевода на этот язык – на английском
    /// - parameter locale: Локаль, nil – язык приложения
    static func text(_ key: String, locale: Locale?) -> String {
        guard let locale = locale else {
            return Strings.text(key)
        }

        let preferences = locale.languageCode.map { code in return [code] } ?? []

        return Strings.bundle(for: preferences).localizedString(forKey: key, value: nil, table: nil)
    }

    /// Бандл перевода, ближайшего к заданным языкам, без совпадения – английского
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

// MARK: - Язык приложения

extension Strings {
    /// Язык текстов MothUI
    static let locale = Locale(
        identifier: Bundle.preferredLocalizations(
            from: Bundle.module.localizations,
            forPreferences: Bundle.main.preferredLocalizations
        ).first ?? Constants.fallbackLanguage
    )
}

private extension Strings {
    /// Перевод на языке, который выбрало приложение, а не устройство
    static let bundle = Strings.bundle(for: Bundle.main.preferredLocalizations)
}

// MARK: - Константы

private extension Strings {
    enum Constants {
        /// Расширение папки перевода
        static let lprojExtension = "lproj"

        /// Язык, если среди переводов нет языка приложения
        static let fallbackLanguage = "en"
    }
}
#endif
