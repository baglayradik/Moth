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
