import Foundation
@testable import MothCore

/// In-memory storage that can hold the first write until the test releases it
actor StubStorage: LogStorage {
    /// Saved entries in insertion order
    private(set) var stored: [LogEntry] = []

    /// How many times retention limits were applied
    private(set) var retentionCount = Int.zero

    /// Whether to hold the next write until unblock
    private var blocksNextAppend: Bool

    /// Continuation of the held write
    private var blockedAppend: CheckedContinuation<Void, Never>?

    /// Creates a storage that holds the first write when needed
    init(blocksFirstAppend: Bool = false) {
        self.blocksNextAppend = blocksFirstAppend
    }

    /// Whether a write is waiting for the test to release it
    var isAppendBlocked: Bool {
        return self.blockedAppend != nil
    }

    /// Releases the held write
    func unblock() {
        self.blockedAppend?.resume()
        self.blockedAppend = nil
    }

    /// Appends entries, holding the first one when needed
    func append(_ entries: [LogEntry]) async {
        if self.blocksNextAppend {
            self.blocksNextAppend = false

            await withCheckedContinuation { continuation in
                self.blockedAppend = continuation
            }
        }

        self.stored.append(contentsOf: entries)
    }

    /// Returns entries matching the query
    func entries(matching query: LogQuery) -> [LogEntry] {
        return self.stored.applying(query)
    }

    /// Page of entries after the cursor, the insertion number is the array index
    func page(matching query: LogQuery, after cursor: LogCursor?, limit: Int) -> LogPage {
        let numbered = self.stored.enumerated().map { index, entry in
            return StoredEntry(seq: Int64(index), entry: entry)
        }

        return numbered.page(matching: query, after: cursor, limit: limit)
    }

    /// Counts entries matching the query filters
    func count(matching query: LogQuery) -> Int {
        return self.stored.count { entry in return query.matches(entry) }
    }

    /// Summary of entries matching the query filters
    func summary(
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) -> LogSummary {
        return self.stored.summary(
            matching: query,
            bucketCount: bucketCount,
            slowThreshold: slowThreshold
        )
    }

    /// Deletes entries matching the query filters
    func remove(matching query: LogQuery) {
        self.stored.removeAll { entry in return query.matches(entry) }
    }

    /// Retention limits are not applied, only calls are counted
    func applyRetention(_ retention: LogRetention, now: Date) {
        self.retentionCount += 1
    }

    /// Size is not measured
    func size() -> Int? {
        return nil
    }
}
