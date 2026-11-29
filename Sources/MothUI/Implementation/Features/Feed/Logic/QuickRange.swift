#if os(iOS)
import Foundation

/// Быстрый диапазон шторки «Время»
enum QuickRange: CaseIterable {
    /// Последние 5 минут
    case fiveMinutes

    /// Последние 15 минут
    case fifteenMinutes

    /// Последний час
    case hour

    /// Весь текущий запуск
    case launch

    /// Диапазон до новейшей записи, nil – журнал пуст или начало запуска неизвестно
    nonisolated func range(latest: Date?, launchStart: Date?) -> Range<Date>? {
        guard let latest = latest else {
            return nil
        }

        switch self {
        case .fiveMinutes:
            return latest.addingTimeInterval(-Constants.fiveMinutes)..<latest

        case .fifteenMinutes:
            return latest.addingTimeInterval(-Constants.fifteenMinutes)..<latest

        case .hour:
            return latest.addingTimeInterval(-Constants.hour)..<latest

        case .launch:
            guard let launchStart = launchStart else {
                return nil
            }

            // Новейшая запись под фильтры бывает старше запуска, тогда диапазон пуст
            return launchStart..<max(latest, launchStart)
        }
    }

    /// Локализованное название капсулы
    var title: String {
        switch self {
        case .fiveMinutes:
            return Strings.text(Constants.fiveMinutesKey)

        case .fifteenMinutes:
            return Strings.text(Constants.fifteenMinutesKey)

        case .hour:
            return Strings.text(Constants.hourKey)

        case .launch:
            return Strings.text(Constants.launchKey)
        }
    }
}

// MARK: - Константы

private extension QuickRange {
    enum Constants {
        /// Ключ «5 мин»
        static let fiveMinutesKey = "time.fiveMinutes"

        /// Ключ «15 мин»
        static let fifteenMinutesKey = "time.fifteenMinutes"

        /// Ключ «1 час»
        static let hourKey = "time.hour"

        /// Ключ «Весь запуск»
        static let launchKey = "time.launch"

        /// Пять минут в секундах
        static let fiveMinutes: TimeInterval = 300

        /// Пятнадцать минут в секундах
        static let fifteenMinutes: TimeInterval = 900

        /// Час в секундах
        static let hour: TimeInterval = 3_600
    }
}
#endif
