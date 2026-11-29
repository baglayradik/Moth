import Foundation
import os

/// Получатель, который выводит записи в единый журнал системы
public struct OSLogSink: LogSink {
    /// Подсистема журнала
    private let subsystem: String

    /// Создаёт получатель, по умолчанию подсистема – bundle id приложения
    public init(subsystem: String? = nil) {
        self.subsystem = subsystem ?? Bundle.main.bundleIdentifier ?? Constants.defaultSubsystem
    }

    /// Получатель следует настройке вывода в консоль
    public var output: LogOutput {
        return .console
    }

    /// Выводит текст записи в журнал категории записи
    public func receive(_ entry: LogEntry) {
        let logger = Logger(subsystem: self.subsystem, category: entry.category.rawValue)
        let type = OSLogSink.logType(for: entry.level)

        // Запись уже замаскирована, поэтому текст публичный
        logger.log(level: type, "\(entry.consoleText, privacy: .public)")
    }
}

// MARK: - Уровни

private extension OSLogSink {
    /// Тип журнала, который соответствует уровню записи
    static func logType(for level: LogLevel) -> OSLogType {
        switch level {
        case .debug:
            return .debug

        case .info:
            return .info

        case .warning:
            return .default

        case .error:
            return .error
        }
    }
}

// MARK: - Константы

private extension OSLogSink {
    enum Constants {
        /// Подсистема, если у приложения нет bundle id
        static let defaultSubsystem = "Moth"
    }
}
