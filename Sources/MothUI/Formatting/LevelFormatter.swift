#if os(iOS)
import Foundation
import MothCore

/// Форматтер уровня записи на языке приложения или заданной локали
struct LevelFormatter {
    /// Уровень записи
    private let level: LogLevel

    /// Локаль языка, nil – язык приложения
    private let locale: Locale?

    /// Создаёт форматтер уровня
    init(level: LogLevel, locale: Locale? = nil) {
        self.level = level
        self.locale = locale
    }

    /// Название уровня: `Ошибка`, `Предупреждение`, `Инфо`, `Отладка`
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

// MARK: - Константы

private extension LevelFormatter {
    enum Constants {
        /// Ключ названия уровня debug
        static let debugKey = "level.debug"

        /// Ключ названия уровня info
        static let infoKey = "level.info"

        /// Ключ названия уровня warning
        static let warningKey = "level.warning"

        /// Ключ названия уровня error
        static let errorKey = "level.error"
    }
}
#endif
