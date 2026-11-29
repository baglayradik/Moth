import Foundation
import os

/// Sink that writes entries to the unified system log
public struct OSLogSink: LogSink {
    /// Подсистема журнала
    private let subsystem: String

    /// Creates a sink, the subsystem defaults to the app bundle ID
    public init(subsystem: String? = nil) {
        self.subsystem = subsystem ?? Bundle.main.bundleIdentifier ?? Constants.defaultSubsystem
    }

    /// Follows the console setting
    public var output: LogOutput {
        return .console
    }

    /// Writes the entry text to the system log under the entry category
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
