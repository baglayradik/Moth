import Foundation
import os

/// Sink that writes entries to the unified system log
public struct OSLogSink: LogSink {
    /// Subsystem of the system log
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

        // The entry is already masked, so the text is public
        logger.log(level: type, "\(entry.consoleText, privacy: .public)")
    }
}

// MARK: - Levels

private extension OSLogSink {
    /// Log type that matches the entry level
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

// MARK: - Constants

private extension OSLogSink {
    enum Constants {
        /// Subsystem when the app has no bundle ID
        static let defaultSubsystem = "Moth"
    }
}
