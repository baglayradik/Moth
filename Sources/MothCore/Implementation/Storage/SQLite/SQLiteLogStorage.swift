import Foundation

/// Persistent log entry storage in an SQLite database with text search
actor SQLiteLogStorage {
    /// Database file name in the storage directory
    static let fileName = "moth.sqlite"

    /// Name the corrupted database file is set aside under
    static let corruptedFileName = "moth.corrupted.sqlite"

    /// Maximum number of buffered entries while the database is unavailable
    static let pendingLimit = 1000

    /// Pause between attempts to open an unavailable database on write
    static let retryInterval: TimeInterval = 5

    /// Default directory, Moth in the app folder inside Application Support
    static var defaultDirectory: URL {
        // Without the bundle ID several unsandboxed apps would share one database
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let base = Bundle.main.bundleIdentifier.map { bundleID in
            return support.appendingPathComponent(bundleID, isDirectory: true)
        } ?? support

        return base.appendingPathComponent(Constants.defaultDirectoryName, isDirectory: true)
    }

    /// Database directory
    let directory: URL

    /// Source of the current time
    let now: @Sendable () -> Date

    /// Open connection, nil when the database is not open yet or unavailable
    var connection: SQLiteConnection?

    /// Entries waiting to be written while the database is unavailable, in append order
    var pending: [LogEntry] = []

    /// Time of the last attempt to open the database
    var lastOpenAttempt: Date?

    /// Time of the last failed write to the open database, for example when out of space
    var lastWriteFailure: Date?

    /// Creates the storage, the database opens on first access
    init(directory: URL, now: @escaping @Sendable () -> Date = Date.init) {
        self.directory = directory
        self.now = now
    }
}

// MARK: - LogStorage

extension SQLiteLogStorage: LogStorage {
    /// Appends entries in one transaction, skipping an entry whose ID is already stored
    func append(_ entries: [LogEntry]) throws {
        try self.store(entries, retryingOpenAfter: SQLiteLogStorage.retryInterval)
    }

    /// Returns entries for the query, decoding JSON off the actor so reads do not block writes
    nonisolated func entries(matching query: LogQuery) async throws -> [LogEntry] {
        switch try await self.rows(matching: query) {
        case let .stored(payloads):
            let decoder = JSONDecoder.moth()

            // One broken entry must not break viewing the whole log
            return payloads.compactMap { payload in
                return try? decoder.decode(LogEntry.self, from: payload)
            }

        case let .buffered(entries):
            return entries
        }
    }

    /// Counts entries that match the query filters
    func count(matching query: LogQuery) throws -> Int {
        return try self.withDatabaseOrBuffer { connection in
            return try SQLiteLogStorage.count(matching: query, in: connection)
        } buffer: {
            return self.pending.count { entry in return query.matches(entry) }
        }
    }

    /// Removes entries matching the query filters from the database and the buffer
    func remove(matching query: LogQuery) throws {
        let statement = SQLiteLogStorage.removeCommand(for: query)

        self.pending.removeAll { entry in return query.matches(entry) }

        if query.hasNoFilters {
            // The set-aside corrupted database holds entries that a full clear must not keep
            let corruptedURL = self.directory.appendingPathComponent(
                SQLiteLogStorage.corruptedFileName
            )
            try? FileManager.default.removeItem(at: corruptedURL)
        }

        try self.withDatabaseOrBuffer { connection in
            try connection.run(statement.sql, statement.values)
        } buffer: {
            // shortcut: a closed database file is not cleared, remember the removal if it matters
            return
        }
    }

    /// Tries to open an unavailable database right away and flush the buffer into it
    func reopenIfNeeded() async {
        guard self.connection == nil else {
            return
        }

        // store throws only encoding errors of new entries and there are none here
        try? self.store([], retryingOpenAfter: .zero)
    }
}

// MARK: - Selected Rows

extension SQLiteLogStorage {
    /// Selected rows from the database, or buffered entries while it is unavailable
    enum Rows<Row: Sendable>: Sendable {
        /// Rows from the database
        case stored([Row])

        /// Buffered entries in query order
        case buffered([LogEntry])
    }

    /// Entry JSON for the query without decoding, buffered entries if the database is unavailable
    func rows(matching query: LogQuery) throws -> Rows<Data> {
        let statement = SQLiteLogStorage.entriesCommand(for: query)

        return try self.withDatabaseOrBuffer { connection in
            let payloads = try connection.query(statement.sql, statement.values) { row in
                return row.blob(.zero)
            }

            return Rows<Data>.stored(payloads)
        } buffer: {
            return Rows<Data>.buffered(self.pending.applying(query))
        }
    }
}

// MARK: - Full Clear

private extension LogQuery {
    /// Whether the query has no filters and selects every entry, order and page aside
    var hasNoFilters: Bool {
        return self.categories == nil &&
            self.levels == nil &&
            self.launchID == nil &&
            self.minDuration == nil &&
            self.since == nil &&
            self.until == nil &&
            self.normalizedText == nil
    }
}

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Default storage directory name
        static let defaultDirectoryName = "Moth"
    }
}
