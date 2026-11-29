import Foundation

/// Reads, clears and exports the log
public protocol LogReader: Sendable {
    /// Returns entries matching the query, including those queued before the call
    func entries(matching query: LogQuery) async throws -> [LogEntry]

    /// Counts entries matching the query filters, including those queued before the call
    func count(matching query: LogQuery) async throws -> Int

    /// Deletes entries matching the query filters, including those queued before the call
    func clear(matching query: LogQuery) async throws

    /// Exports entries matching the query filters, oldest first
    func export(_ format: LogExportFormat, matching query: LogQuery) async throws -> Data
}

// MARK: - Весь журнал

extension LogReader {
    /// Returns all entries of the log
    public func entries() async throws -> [LogEntry] {
        return try await self.entries(matching: LogQuery())
    }

    /// Counts all entries of the log
    public func count() async throws -> Int {
        return try await self.count(matching: LogQuery())
    }

    /// Deletes all entries of the log
    public func clear() async throws {
        try await self.clear(matching: LogQuery())
    }

    /// Exports the whole log, oldest first
    public func export(_ format: LogExportFormat) async throws -> Data {
        return try await self.export(format, matching: LogQuery())
    }
}
