import Foundation

/// Storage that keeps the newest log entries in memory
actor InMemoryLogStorage {
    /// Entries with insertion numbers in insertion order
    private var stored: [StoredEntry] = []

    /// Insertion number of the next entry
    private var nextSeq: Int64 = .zero

    /// Maximum number of entries in memory
    private let limit: Int

    init(limit: Int) {
        self.limit = limit
    }
}

// MARK: - LogStorage

extension InMemoryLogStorage: LogStorage {
    /// Appends entries and drops the oldest ones over the limit
    func append(_ entries: [LogEntry]) {
        let numbered = entries.enumerated().map { index, entry in
            return StoredEntry(seq: self.nextSeq + Int64(index), entry: entry)
        }

        self.nextSeq += Int64(entries.count)
        self.stored.append(contentsOf: numbered)

        let overflow = self.stored.count - self.limit

        guard overflow > 0 else {
            return
        }

        self.stored.removeFirst(overflow)
    }

    /// Returns entries that match the query
    func entries(matching query: LogQuery) -> [LogEntry] {
        return self.stored.map { stored in return stored.entry }.applying(query)
    }

    /// Page of entries after the cursor, removing other entries does not shift it
    func page(matching query: LogQuery, after cursor: LogCursor?, limit: Int) -> LogPage {
        return self.stored.page(matching: query, after: cursor, limit: limit)
    }

    /// Counts entries that match the query filters
    func count(matching query: LogQuery) -> Int {
        return self.stored.count { stored in return query.matches(stored.entry) }
    }

    /// Summary of entries matching the query filters
    func summary(
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) -> LogSummary {
        return self.stored
            .map { stored in return stored.entry }
            .summary(matching: query, bucketCount: bucketCount, slowThreshold: slowThreshold)
    }

    /// Removes entries that match the query filters
    func remove(matching query: LogQuery) {
        self.stored.removeAll { stored in return query.matches(stored.entry) }
    }

    /// Removes entries older than maxAge, maxSize does not apply to memory
    func applyRetention(_ retention: LogRetention, now: Date) {
        guard let maxAge = retention.maxAge?.seconds else {
            return
        }

        let threshold = now.addingTimeInterval(-maxAge)

        self.stored.removeAll { stored in return stored.entry.date < threshold }
    }

    /// Memory size is not measured
    func size() -> Int? {
        return nil
    }

    /// Memory needs no reopening so this does nothing
    func reopenIfNeeded() {
        return
    }
}
