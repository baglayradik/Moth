/// Важность записи лога, от наименее к наиболее важной
public enum LogLevel: String, CaseIterable, Codable, Sendable {
    /// Подробности для отладки
    case debug
    
    /// Обычное событие
    case info
    
    /// Что-то пошло не так, но работа продолжается
    case warning
    
    /// Ошибка
    case error

    /// Порядковый номер уровня, он же хранится в базе, поэтому задан явно
    var ordinal: Int {
        switch self {
        case .debug:
            return 0

        case .info:
            return 1

        case .warning:
            return 2

        case .error:
            return 3
        }
    }
}

// MARK: - Comparable

extension LogLevel: Comparable {
    /// Сравнивает уровни по важности
    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        return lhs.ordinal < rhs.ordinal
    }
}
