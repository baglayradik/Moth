import Foundation

/// Persistent or in-memory log entry storage
protocol LogStorage: Sendable {
    /// Appends entries to the storage
    func append(_ entries: [LogEntry]) async throws

    /// Returns entries that match the query
    func entries(matching query: LogQuery) async throws -> [LogEntry]

    /// Page of filtered entries after the cursor in query order, ignoring its limit and offset
    func page(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) async throws -> LogPage

    /// Counts entries matching the filters, ignoring order and page
    func count(matching query: LogQuery) async throws -> Int

    /// Summary of entries matching the filters, ignoring order and page, without full decoding
    func summary(
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) async throws -> LogSummary

    /// Removes entries matching the filters, ignoring order and page
    func remove(matching query: LogQuery) async throws

    /// Removes entries that exceed the retention limits
    func applyRetention(_ retention: LogRetention, now: Date) async throws

    /// Size taken by the log in bytes
    func size() async -> Int?

    /// Reopens storage that was unavailable, for example before the device was unlocked
    func reopenIfNeeded() async
}
