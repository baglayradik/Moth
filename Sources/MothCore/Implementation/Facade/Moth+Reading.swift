import Foundation

// MARK: - Reading

extension Moth: LogReader, LogStore {
    /// Returns entries matching the query, including ones queued before the call
    public func entries(matching query: LogQuery) async throws -> [LogEntry] {
        await self.pipeline.waitForQueue()

        return try await self.storage.entries(matching: query)
    }

    /// Page of entries in query order ignoring its limit and offset, a limit below one becomes one
    package func page(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) async throws -> LogPage {
        await self.pipeline.waitForQueue()

        return try await self.storage.page(
            matching: query,
            after: cursor,
            limit: Swift.max(limit, Constants.minimumLimit)
        )
    }

    /// Counts entries matching the query filters, including ones queued before the call
    public func count(matching query: LogQuery) async throws -> Int {
        await self.pipeline.waitForQueue()

        return try await self.storage.count(matching: query)
    }

    /// Deletes entries matching the query filters, including ones queued before the call
    public func clear(matching query: LogQuery) async throws {
        try await self.pipeline.clear(matching: query)
    }

    /// New stream of log changes, a slow subscriber keeps only the last 100 events
    package var changes: AsyncStream<LogChange> {
        return self.pipeline.changes
    }
}

// MARK: - Summary

extension Moth {
    /// Summary for the query filters ignoring limit, offset and order, at most bucketCount buckets
    package func summary(
        matching query: LogQuery,
        bucketCount: Int
    ) async throws -> LogSummary {
        await self.pipeline.waitForQueue()

        return try await self.storage.summary(
            matching: query,
            bucketCount: Swift.max(bucketCount, Constants.minimumLimit),
            slowThreshold: self.slowRequestThreshold
        )
    }
}

// MARK: - Launches

extension Moth {
    /// All app launches from newest to oldest, ignoring filters
    package func launches() async throws -> [LogLaunch] {
        await self.pipeline.waitForQueue()

        let entries = try await self.launchEntries()

        return entries.reversed().map { entry in
            return LogLaunch(
                id: entry.launchID,
                date: entry.date,
                info: LaunchInfo.info(of: entry) ?? [:]
            )
        }
    }
}

// MARK: - Category settings

extension Moth {
    /// Built-in, configured and saved categories
    package var categories: [LogCategory] {
        return self.settings.knownCategories
    }

    /// Returns whether the output is enabled for the category
    package func isEnabled(_ output: LogOutput, for category: LogCategory) -> Bool {
        return self.settings.isEnabled(output, for: category)
    }

    /// Enables or disables the output for the category and saves the setting
    package func setEnabled(_ isEnabled: Bool, output: LogOutput, for category: LogCategory) {
        self.settings.setEnabled(isEnabled, output: output, for: category)
    }
}

// MARK: - Retention

extension Moth {
    /// Active retention limits picked on the device or taken from the configuration
    package var retention: LogRetention {
        return self.pipeline.currentRetention
    }

    /// Saves retention limits on the device and deletes entries beyond them right away
    package func setRetention(_ retention: LogRetention) async {
        self.preferences.setRetention(retention)
        await self.pipeline.setRetention(retention)
    }

    /// Log size in bytes, nil for an in-memory log or an unavailable database
    package func storageSize() async -> Int? {
        return await self.storage.size()
    }
}

// MARK: - Time zone

extension Moth {
    /// Time zone of entry times picked on the device or taken from the configuration
    package var timeZone: TimeZone {
        return self.preferences.timeZone ?? self.configuredTimeZone
    }

    /// Saves the time zone of entry times on the device
    package func setTimeZone(_ timeZone: TimeZone) {
        self.preferences.setTimeZone(timeZone)
    }
}

// MARK: - Constants

private extension Moth {
    enum Constants {
        /// Smallest allowed page size and summary bucket count
        static let minimumLimit = 1
    }
}
