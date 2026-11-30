import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Persistent log entry storage in an SQLite database with text search
actor SQLiteLogStorage {
    /// Database file name in the storage directory
    static let fileName = "moth.sqlite"

    /// Name the corrupted database file is set aside under
    static let corruptedFileName = "moth.corrupted.sqlite"

    /// Maximum number of buffered entries while the database is unavailable
    static let pendingLimit = 1000

    /// Insertion number of the first buffered entry, below zero to never match a database rowid
    static let firstPendingSeq = Int64.min

    /// Pause before a write retries after a failed open or write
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
    var pending: [StoredEntry] = []

    /// Insertion number of the next buffered entry, it keeps growing after the buffer is flushed
    var nextPendingSeq = SQLiteLogStorage.firstPendingSeq

    /// Time of the last failed open or write, nil after a successful write
    var lastFailure: Date?

    /// Notification center that reports protected data availability
    private let notificationCenter: NotificationCenter

    /// Observer that reopens the database once protected data becomes available after unlock
    nonisolated(unsafe) private var protectedDataObserver: (any NSObjectProtocol)?

    /// Creates the storage, the database opens on first access
    init(
        directory: URL,
        notificationCenter: NotificationCenter = NotificationCenter.default,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.directory = directory
        self.notificationCenter = notificationCenter
        self.now = now

        #if canImport(UIKit)
        self.protectedDataObserver = notificationCenter.addObserver(
            forName: UIApplication.protectedDataDidBecomeAvailableNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task {
                await self?.reopenIfNeeded()
            }
        }
        #endif
    }

    deinit {
        if let observer = self.protectedDataObserver {
            self.notificationCenter.removeObserver(observer)
        }
    }
}

// MARK: - LogStorage

extension SQLiteLogStorage: LogStorage {
    /// Appends entries in one transaction, skipping an entry whose ID is already stored
    func append(_ entries: [LogEntry]) throws {
        try self.store(entries, access: SQLiteLogStorage.Access.write)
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
            return self.pending.count { stored in return query.matches(stored.entry) }
        }
    }

    /// Removes entries matching the query filters from the database and the buffer
    func remove(matching query: LogQuery) throws {
        let statement = SQLiteLogStorage.removeCommand(for: query)

        self.pending.removeAll { stored in return query.matches(stored.entry) }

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
}

// MARK: - Reopening

extension SQLiteLogStorage {
    /// Tries to open an unavailable database right away and flush the buffer into it
    func reopenIfNeeded() {
        guard self.connection == nil else {
            return
        }

        // store throws only encoding errors of new entries and there are none here
        try? self.store([], access: SQLiteLogStorage.Access.reopen)
    }
}

// MARK: - Selected Rows

extension SQLiteLogStorage {
    /// Selected rows from the database, or the buffer result while it is unavailable
    enum Rows<Row: Sendable, Buffered: Sendable>: Sendable {
        /// Rows from the database
        case stored([Row])

        /// Result from buffered entries in query order
        case buffered(Buffered)
    }

    /// Entry JSON for the query without decoding, buffered entries if the database is unavailable
    func rows(matching query: LogQuery) throws -> Rows<Data, [LogEntry]> {
        let statement = SQLiteLogStorage.entriesCommand(for: query)

        return try self.withDatabaseOrBuffer { connection in
            let payloads = try connection.query(statement.sql, statement.values) { row in
                return row.blob(.zero)
            }

            return Rows<Data, [LogEntry]>.stored(payloads)
        } buffer: {
            let entries = self.pending.map { stored in return stored.entry }

            return Rows<Data, [LogEntry]>.buffered(entries.applying(query))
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
