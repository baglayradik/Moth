import Foundation
import os

/// Настройки вывода по категориям, сохраняемые в UserDefaults
final class CategorySettings: Sendable {
    /// Хранилище настроек
    nonisolated(unsafe) private let defaults: UserDefaults

    /// Категории, переданные в конфигурации
    private let configuredCategories: [LogCategory]

    /// Включён ли вывод в консоль, пока настройка не сохранена
    private let isConsoleEnabledByDefault: Bool

    /// Сохранённые настройки по имени категории и имени назначения
    private let saved: OSAllocatedUnfairLock<[String: [String: Bool]]>

    /// Читает сохранённые настройки из набора UserDefaults или из стандартного
    init(
        suiteName: String?,
        configuredCategories: [LogCategory],
        isConsoleEnabledByDefault: Bool
    ) {
        let defaults = CategorySettings.defaults(suiteName: suiteName)
        let savedSettings = CategorySettings.savedSettings(in: defaults)

        self.defaults = defaults
        self.configuredCategories = configuredCategories
        self.isConsoleEnabledByDefault = isConsoleEnabledByDefault
        self.saved = OSAllocatedUnfairLock(initialState: savedSettings)
    }

    /// Возвращает, включён ли вывод для категории
    func isEnabled(_ output: LogOutput, for category: LogCategory) -> Bool {
        let value = self.saved.withLock { saved in
            return saved[category.rawValue]?[output.rawValue]
        }

        switch output {
        case LogOutput.storage:
            return value ?? Constants.isStorageEnabledByDefault

        default:
            // Консоль и будущие назначения вроде консоли по умолчанию следуют настройке консоли
            return value ?? self.isConsoleEnabledByDefault
        }
    }

    /// Включает или выключает вывод для категории и сразу сохраняет настройку
    func setEnabled(_ isEnabled: Bool, output: LogOutput, for category: LogCategory) {
        self.saved.withLock { state in
            state[category.rawValue, default: [:]][output.rawValue] = isEnabled
            self.defaults.set(state, forKey: Constants.key)
        }
    }

    /// Встроенные, сконфигурированные и сохранённые категории без повторов
    var knownCategories: [LogCategory] {
        let savedNames = self.saved.withLock { saved in return saved.keys.sorted() }
        let savedCategories = savedNames.map { name in return LogCategory(name) }

        return CategorySettings.withoutDuplicates(
            LogCategory.builtIn + self.configuredCategories + savedCategories
        )
    }
}

// MARK: - Чтение настроек

private extension CategorySettings {
    /// Набор UserDefaults по имени, без имени или для недоступного набора – стандартный
    static func defaults(suiteName: String?) -> UserDefaults {
        guard let suiteName, let defaults = UserDefaults(suiteName: suiteName) else {
            return UserDefaults.standard
        }

        return defaults
    }

    /// Сохранённые настройки, категория со значением неверного формата считается отсутствующей
    static func savedSettings(in defaults: UserDefaults) -> [String: [String: Bool]] {
        let saved = defaults.dictionary(forKey: Constants.key) ?? [:]

        return saved.compactMapValues { outputs in return outputs as? [String: Bool] }
    }
}

// MARK: - Список категорий

private extension CategorySettings {
    /// Убирает повторы и сохраняет порядок первого появления
    static func withoutDuplicates(_ categories: [LogCategory]) -> [LogCategory] {
        var seen = Set<LogCategory>()

        return categories.filter { category in return seen.insert(category).inserted }
    }
}

// MARK: - Константы

private extension CategorySettings {
    enum Constants {
        /// Ключ UserDefaults, под которым хранятся настройки
        static let key = "moth.settings"

        /// Запись в хранилище включена, пока настройка не сохранена
        static let isStorageEnabledByDefault = true
    }
}
