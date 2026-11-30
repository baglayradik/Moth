import Foundation

/// Internal MothCore and MothUI contract that adds pages, summary and settings to LogReader
package protocol LogStore: LogReader {
    /// Current app launch identifier
    var launchID: UUID { get }

    /// Slow request threshold in seconds, always finite and greater than zero
    var slowRequestThreshold: TimeInterval { get }

    /// Time zone from the configuration, in effect until another one is chosen on the device
    var configuredTimeZone: TimeZone { get }

    /// Page of entries in query order without its limit and offset, a limit below one counts as one
    func page(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) async throws -> LogPage

    /// Summary for the query filters without limit, offset and order, at most bucketCount buckets
    func summary(matching query: LogQuery, bucketCount: Int) async throws -> LogSummary

    /// App launches from newest to oldest
    func launches() async throws -> [LogLaunch]

    /// New stream of journal changes, a slow subscriber keeps only the last 100 events
    var changes: AsyncStream<LogChange> { get }

    /// Returns whether the output is enabled for the category
    func isEnabled(_ output: LogOutput, for category: LogCategory) -> Bool

    /// Enables or disables the output for the category and saves the setting
    func setEnabled(_ isEnabled: Bool, output: LogOutput, for category: LogCategory)

    /// Retention limits in effect, chosen on the device or taken from the configuration
    var retention: LogRetention { get }

    /// Saves retention limits on the device and removes entries beyond them right away
    func setRetention(_ retention: LogRetention) async

    /// Journal size in bytes, nil when the size is not computed or the journal is unavailable
    func storageSize() async -> Int?

    /// Saves the entry time zone on the device
    func setTimeZone(_ timeZone: TimeZone)
    
    /// Entry time zone, chosen on the device or taken from the configuration
    var timeZone: TimeZone { get }
    
    /// Built-in, configured and saved categories
    var categories: [LogCategory] { get }
}

// MARK: - Defaults

extension LogStore {
    /// First page of entries for the query, by default 100 entries of the whole journal
    package func page(
        matching query: LogQuery = LogQuery(),
        limit: Int = 100
    ) async throws -> LogPage {
        return try await self.page(matching: query, after: nil, limit: limit)
    }

    /// Summary for the query filters, by default of the whole journal with at most 60 buckets
    package func summary(matching query: LogQuery = LogQuery()) async throws -> LogSummary {
        return try await self.summary(matching: query, bucketCount: Constants.bucketCount)
    }
}

// MARK: - Constants

private enum Constants {
    /// Default maximum number of summary buckets
    static let bucketCount = 60
}
