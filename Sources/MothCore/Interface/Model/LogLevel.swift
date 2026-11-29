/// Importance of a log entry, from least to most important
public enum LogLevel: String, CaseIterable, Codable, Sendable {
    /// Details for debugging
    case debug
    
    /// Regular event
    case info
    
    /// Something went wrong, but work goes on
    case warning
    
    /// Something failed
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
    /// Compares levels by importance
    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        return lhs.ordinal < rhs.ordinal
    }
}
