import Foundation

// MARK: - Настройки категорий

extension Moth {
    /// Встроенные, сконфигурированные и сохранённые категории
    package var categories: [LogCategory] {
        return self.settings.knownCategories
    }

    /// Возвращает, включён ли вывод для категории
    package func isEnabled(_ output: LogOutput, for category: LogCategory) -> Bool {
        return self.settings.isEnabled(output, for: category)
    }

    /// Включает или выключает вывод для категории и сохраняет настройку
    package func setEnabled(_ isEnabled: Bool, output: LogOutput, for category: LogCategory) {
        self.settings.setEnabled(isEnabled, output: output, for: category)
    }
}

// MARK: - Хранение

extension Moth {
    /// Действующие лимиты хранения: выбранные на устройстве или из конфигурации
    package var retention: LogRetention {
        return self.pipeline.currentRetention
    }

    /// Сохраняет лимиты хранения на устройстве и сразу удаляет записи сверх них
    package func setRetention(_ retention: LogRetention) async {
        self.preferences.setRetention(retention)
        await self.pipeline.setRetention(retention)
    }

    /// Занятый журналом размер в байтах, nil – для журнала в памяти или недоступной базы
    package func storageSize() async -> Int? {
        return await self.storage.size()
    }
}

// MARK: - Часовой пояс

extension Moth {
    /// Часовой пояс времени записей: выбранный на устройстве или из конфигурации
    package var timeZone: TimeZone {
        return self.preferences.timeZone ?? self.configuredTimeZone
    }

    /// Сохраняет часовой пояс времени записей на устройстве
    package func setTimeZone(_ timeZone: TimeZone) {
        self.preferences.setTimeZone(timeZone)
    }
}
