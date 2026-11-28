import Foundation

// MARK: - Настройки категорий

extension Moth {
    /// Встроенные, сконфигурированные и сохранённые категории
    public var categories: [LogCategory] {
        return self.settings.knownCategories
    }

    /// Возвращает, включён ли вывод для категории
    public func isEnabled(_ output: LogOutput, for category: LogCategory) -> Bool {
        return self.settings.isEnabled(output, for: category)
    }

    /// Включает или выключает вывод для категории и сохраняет настройку
    public func setEnabled(_ isEnabled: Bool, output: LogOutput, for category: LogCategory) {
        self.settings.setEnabled(isEnabled, output: output, for: category)
    }
}

// MARK: - Хранение

extension Moth {
    /// Действующие лимиты хранения: выбранные на устройстве или из конфигурации
    public var retention: Moth.Retention {
        return self.pipeline.currentRetention
    }

    /// Сохраняет лимиты хранения на устройстве и сразу удаляет записи сверх них
    public func setRetention(_ retention: Moth.Retention) async {
        self.preferences.setRetention(retention)
        await self.pipeline.setRetention(retention)
    }

    /// Занятый журналом размер в байтах, nil – для журнала в памяти или недоступной базы
    public func storageSize() async -> Int? {
        return await self.storage.size()
    }
}

// MARK: - Часовой пояс

extension Moth {
    /// Часовой пояс времени записей: выбранный на устройстве или из конфигурации
    public var timeZone: TimeZone {
        return self.preferences.timeZone ?? self.configuredTimeZone
    }

    /// Сохраняет часовой пояс времени записей на устройстве
    public func setTimeZone(_ timeZone: TimeZone) {
        self.preferences.setTimeZone(timeZone)
    }
}
