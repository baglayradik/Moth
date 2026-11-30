import Foundation

// MARK: - Buffer

extension SQLiteLogStorage {
    /// Unavailable database error that makes the storage use the buffer
    struct UnavailableError: Error {}

    /// Writes the buffer and entries in one transaction, keeping them buffered if unavailable
    func store(_ entries: [LogEntry], retryingOpenAfter interval: TimeInterval) throws {
        let encoder = JSONEncoder.moth()
        // New entries are encoded upfront so an encoding error reaches the caller
        let newRows = try self.encodedRows(of: entries, with: encoder)

        guard self.isWriteDue(retryingAfter: interval) else {
            self.buffer(entries)

            return
        }

        do {
            try self.withDatabase(retryingOpenAfter: interval) { connection in
                // The buffer is encoded only once the database is open and goes first to keep order
                let rows = try self.encodedRows(of: self.pending, with: encoder) + newRows

                try connection.transaction { () throws(SQLiteError) in
                    for row in rows {
                        try self.insert(row.entry, payload: row.payload, into: connection)
                    }
                }
            }
        } catch {
            // Without a pause after a disk error every new append would rewrite the whole buffer
            if error is SQLiteLogStorage.UnavailableError == false {
                self.lastWriteFailure = self.now()
            }

            // Entries are not lost on an unavailable database or a disk error
            self.buffer(entries)

            return
        }

        self.pending.removeAll()
        self.lastWriteFailure = nil
    }

    /// Runs the action on the database, recreating it and retrying once on corruption
    func withDatabase<T>(
        retryingOpenAfter interval: TimeInterval?,
        _ body: (SQLiteConnection) throws -> T
    ) throws -> T {
        let connection = try self.availableConnection(retryingOpenAfter: interval)

        do {
            return try body(connection)
        } catch {
            guard (error as? SQLiteError)?.isCorruption == true else {
                throw error
            }

            return try self.retriedOnFreshDatabase(body)
        }
    }

    /// Runs the action on the database, or the buffer action while the database is unavailable
    func withDatabaseOrBuffer<T>(
        _ database: (SQLiteConnection) throws -> T,
        buffer: () -> T
    ) throws -> T {
        do {
            // Only writes retry opening after a pause, other calls use the buffer meanwhile
            return try self.withDatabase(retryingOpenAfter: nil, database)
        } catch is SQLiteLogStorage.UnavailableError {
            return buffer()
        }
    }
}

// MARK: - Reopening

private extension SQLiteLogStorage {
    /// Open connection, or a new one if interval has passed since the last open attempt
    func availableConnection(
        retryingOpenAfter interval: TimeInterval?
    ) throws(SQLiteLogStorage.UnavailableError) -> SQLiteConnection {
        if let connection = self.connection {
            return connection
        }

        if let lastOpenAttempt = self.lastOpenAttempt {
            guard
                let interval,
                self.isOpenAttemptDue(after: lastOpenAttempt, interval: interval)
            else {
                throw SQLiteLogStorage.UnavailableError()
            }
        }

        do throws(SQLiteError) {
            return try self.openDatabase()
        } catch {
            throw SQLiteLogStorage.UnavailableError()
        }
    }

    /// Checks whether it is time to write to the database again after a failed write
    func isWriteDue(retryingAfter interval: TimeInterval) -> Bool {
        guard let lastWriteFailure = self.lastWriteFailure else {
            return true
        }

        return self.isOpenAttemptDue(after: lastWriteFailure, interval: interval)
    }

    /// Checks whether it is time to try opening the database again after lastOpenAttempt
    func isOpenAttemptDue(after lastOpenAttempt: Date, interval: TimeInterval) -> Bool {
        let elapsed = self.now().timeIntervalSince(lastOpenAttempt)

        // A clock set backwards must not disable retries forever
        return elapsed < .zero || elapsed >= interval
    }

    /// Opens the database, records the attempt time and recreates a corrupted database
    func openDatabase() throws(SQLiteError) -> SQLiteConnection {
        self.lastOpenAttempt = self.now()

        do throws(SQLiteError) {
            return try self.openedConnection()
        } catch {
            guard error.isCorruption else {
                throw error
            }

            return try self.openFreshDatabase()
        }
    }

    /// Retries the action on a fresh database and closes it until the next attempt on failure
    func retriedOnFreshDatabase<T>(
        _ body: (SQLiteConnection) throws -> T
    ) throws(SQLiteLogStorage.UnavailableError) -> T {
        do {
            return try body(try self.openFreshDatabase())
        } catch {
            // A second error does not recover again so corruption cannot loop the write
            self.closeConnection()

            throw SQLiteLogStorage.UnavailableError()
        }
    }

    /// Closes the connection and records the time the retry pause counts from
    func closeConnection() {
        self.connection?.close()
        self.connection = nil
        self.lastOpenAttempt = self.now()
    }

    /// Entries with their JSON for inserting into the database
    func encodedRows(
        of entries: [LogEntry],
        with encoder: JSONEncoder
    ) throws -> [(entry: LogEntry, payload: Data)] {
        return try entries.map { entry in
            return (entry: entry, payload: try encoder.encode(entry))
        }
    }

    /// Appends entries to the buffer and evicts the oldest ones over the limit
    func buffer(_ entries: [LogEntry]) {
        self.pending.append(contentsOf: entries)

        let overflow = self.pending.count - SQLiteLogStorage.pendingLimit

        guard overflow > .zero else {
            return
        }

        self.pending.removeFirst(overflow)
    }
}

// MARK: - Corrupted Database

private extension SQLiteLogStorage {
    /// Sets the corrupted database aside and opens a new one instead
    func openFreshDatabase() throws(SQLiteError) -> SQLiteConnection {
        self.setAsideCorruptedDatabase()
        self.lastOpenAttempt = self.now()

        return try self.openedConnection()
    }

    /// Closes the database, renames its file to corruptedFileName and deletes the journal files
    func setAsideCorruptedDatabase() {
        // The connection closes before the rename, otherwise closing it would touch the new files
        self.connection?.close()
        self.connection = nil

        let fileManager = FileManager.default
        let databasePath = self.databaseURL.path
        let corruptedURL = self.directory.appendingPathComponent(
            SQLiteLogStorage.corruptedFileName
        )
        // If the file is not set aside the new database is corrupted again and opening throws
        try? fileManager.removeItem(at: corruptedURL)
        try? fileManager.moveItem(at: self.databaseURL, to: corruptedURL)

        for suffix in Constants.journalSuffixes {
            try? fileManager.removeItem(atPath: databasePath + suffix)
        }
    }
}

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Suffixes of the WAL and shared-memory files next to the database file
        static let journalSuffixes = ["-wal", "-shm"]
    }
}
