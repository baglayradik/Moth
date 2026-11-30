import Foundation

/// Лимиты хранения и часовой пояс, выбранные на устройстве, сохраняются в UserDefaults
final class LogPreferences: Sendable {
    /// Хранилище настроек
    nonisolated(unsafe) private let defaults: UserDefaults

    /// Лимиты хранения, выбранные на устройстве, nil – не выбирались
    private let savedRetention: Locked<LogRetention?>

    /// Часовой пояс времени записей, выбранный на устройстве, nil – не выбирался
    private let savedTimeZone: Locked<TimeZone?>

    /// Читает сохранённые настройки из набора UserDefaults или из стандартного
    init(suiteName: String?) {
        let defaults = UserDefaults.moth(suiteName: suiteName)
        let timeZone = defaults.string(forKey: Constants.timeZoneKey).flatMap { identifier in
            return TimeZone(identifier: identifier)
        }

        self.defaults = defaults
        self.savedRetention = Locked(LogPreferences.retention(in: defaults))
        self.savedTimeZone = Locked(timeZone)
    }

    /// Лимиты хранения, выбранные на устройстве, nil – действуют лимиты из конфигурации
    var retention: LogRetention? {
        return self.savedRetention.withLock { retention in return retention }
    }

    /// Сохраняет лимиты хранения, отсутствующий лимит сохраняется как «без ограничения»
    func setRetention(_ retention: LogRetention) {
        self.savedRetention.withLock { saved in
            saved = retention

            var stored: [String: Any] = [:]
            stored[Constants.maxAgeKey] = retention.maxAge?.seconds
            stored[Constants.maxSizeKey] = retention.maxSize?.bytes
            self.defaults.set(stored, forKey: Constants.retentionKey)
        }
    }

    /// Часовой пояс, выбранный на устройстве, nil – действует пояс из конфигурации
    var timeZone: TimeZone? {
        return self.savedTimeZone.withLock { timeZone in return timeZone }
    }

    /// Сохраняет часовой пояс времени записей по его идентификатору
    func setTimeZone(_ timeZone: TimeZone) {
        self.savedTimeZone.withLock { saved in
            saved = timeZone
            self.defaults.set(timeZone.identifier, forKey: Constants.timeZoneKey)
        }
    }
}

// MARK: - Чтение настроек

private extension LogPreferences {
    /// Сохранённые лимиты, без сохранённого словаря nil, лимит без значения – без ограничения
    static func retention(in defaults: UserDefaults) -> LogRetention? {
        guard let stored = defaults.dictionary(forKey: Constants.retentionKey) else {
            return nil
        }

        return LogRetention(
            maxAge: (stored[Constants.maxAgeKey] as? TimeInterval).map(LogRetention.Age.seconds),
            maxSize: (stored[Constants.maxSizeKey] as? Int).map(LogRetention.Size.bytes)
        )
    }
}

// MARK: - Константы

private extension LogPreferences {
    enum Constants {
        /// Ключ UserDefaults, под которым хранятся лимиты
        static let retentionKey = "moth.retention"

        /// Ключ возраста записей в словаре лимитов
        static let maxAgeKey = "maxAge"

        /// Ключ размера журнала в словаре лимитов
        static let maxSizeKey = "maxSize"

        /// Ключ UserDefaults, под которым хранится часовой пояс
        static let timeZoneKey = "moth.timeZone"
    }
}
