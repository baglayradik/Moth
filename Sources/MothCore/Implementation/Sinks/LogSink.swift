/// Receiver of log entries after masking and truncation
public protocol LogSink: Sendable {
    /// Output whose category setting decides whether the sink gets an entry
    var output: LogOutput { get }

    /// Receives an entry on the logging queue, so move heavy work elsewhere
    func receive(_ entry: LogEntry)
}

// MARK: - Реализация по умолчанию

extension LogSink {
    /// Follows the storage setting by default
    public var output: LogOutput {
        return .storage
    }
}
