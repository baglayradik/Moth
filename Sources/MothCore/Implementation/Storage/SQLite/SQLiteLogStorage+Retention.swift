import Foundation

// MARK: - Retention

extension SQLiteLogStorage {
    /// Database file size in bytes
    func size() -> Int? {
        return try? self.withDatabase(SQLiteLogStorage.Access.read) { connection in
            return try self.databaseSize(connection)
        }
    }

    /// Removes entries older than maxAge, then the oldest while the database exceeds maxSize
    func applyRetention(_ retention: LogRetention, now: Date) throws {
        try self.withDatabaseOrBuffer { connection in
            if let maxAge = retention.maxAge?.seconds {
                // A full VACUUM would rewrite the file, incremental_vacuum frees space on shrink
                try connection.run(
                    Constants.deleteOlder,
                    [.real(now.addingTimeInterval(-maxAge).timeIntervalSince1970)]
                )
            }

            guard let maxSize = retention.maxSize?.bytes, maxSize > .zero else {
                return
            }

            try self.shrink(toMaxSize: maxSize, in: connection)
        } buffer: {
            // The buffer of an unavailable database is capped by pendingLimit so limits skip it
            return
        }
    }

    /// Deletes the oldest entries until the database fits the size limit
    func shrink(toMaxSize maxSize: Int, in connection: SQLiteConnection) throws(SQLiteError) {
        var hasDeleted = false

        for _ in .zero..<Constants.maxIterations {
            let size = try self.databaseSize(connection)

            guard size > maxSize else {
                break
            }

            let count = try SQLiteLogStorage.count(matching: LogQuery(), in: connection)

            // An empty table cannot shrink any further
            guard count > .zero else {
                break
            }

            try connection.run(
                Constants.deleteOldest,
                [.integer(Int64(self.rowsToDelete(size: size, count: count, maxSize: maxSize)))]
            )
            hasDeleted = true
            // Without a segment merge the FTS index keeps deleted data and the file does not shrink
            try connection.execute(Constants.mergeSearchIndex)
            try connection.execute(Constants.incrementalVacuum)
        }

        guard hasDeleted else {
            return
        }

        // A full merge is expensive so it runs once per pass, not on every step
        try connection.execute(Constants.optimizeSearchIndex)
        try connection.execute(Constants.incrementalVacuum)
        try connection.execute(Constants.checkpoint)
    }
}

// MARK: - Measuring

private extension SQLiteLogStorage {
    /// Estimated number of oldest entries to delete to bring the database within the limit
    func rowsToDelete(size: Int, count: Int, maxSize: Int) -> Int {
        let bytesPerRow = Double(size) / Double(count)
        let estimate = Double(size - maxSize) / bytesPerRow * Constants.margin

        return min(count, max(1, Int(estimate.rounded(.up))))
    }

    /// Database file size in bytes from page count and page size
    func databaseSize(_ connection: SQLiteConnection) throws(SQLiteError) -> Int {
        let pages = try connection.query(Constants.pageCount, []) { row in
            return row.integer(.zero)
        }
        let sizes = try connection.query(Constants.pageSize, []) { row in
            return row.integer(.zero)
        }

        return Int((pages.first ?? .zero) * (sizes.first ?? .zero))
    }
}

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Deletes entries older than the date
        static let deleteOlder = "DELETE FROM entries WHERE date < ?"

        /// Deletes the given number of oldest entries
        static let deleteOldest = """
            DELETE FROM entries WHERE rowid IN \
            (SELECT rowid FROM entries ORDER BY date ASC, rowid ASC LIMIT ?)
            """

        /// Database page count
        static let pageCount = "PRAGMA page_count"

        /// Database page size in bytes
        static let pageSize = "PRAGMA page_size"

        /// Partial merge of search index segments on a delete step
        static let mergeSearchIndex =
            "INSERT INTO entries_fts(entries_fts, rank) VALUES('merge', 500)"

        /// Full merge of search index segments that drops deleted entries
        static let optimizeSearchIndex = "INSERT INTO entries_fts(entries_fts) VALUES('optimize')"

        /// Returns free pages to the system
        static let incrementalVacuum = "PRAGMA incremental_vacuum"

        /// Moves the WAL into the database file and truncates it
        static let checkpoint = "PRAGMA wal_checkpoint(TRUNCATE)"

        /// Maximum number of delete steps per pass
        static let maxIterations = 5

        /// Ten percent margin on the estimated number of entries to delete
        static let margin = 1.1
    }
}
