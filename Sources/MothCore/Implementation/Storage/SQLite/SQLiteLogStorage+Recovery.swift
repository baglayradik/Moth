import Foundation

// MARK: - Buffer

extension SQLiteLogStorage {
    /// Unavailable database error that makes the storage use the buffer
    struct UnavailableError: Error {}

    /// When a call may open the database or write to it after a failure
    enum Access {
        /// Uses an open connection, opens the database only until the first failure
        case read

        /// Retries opening and writing retryInterval after the last failure
        case write

        /// Opens the database right away
        case reopen
    }

    /// Writes the buffer and entries in one transaction, keeping them buffered if unavailable
    func store(_ entries: [LogEntry], access: SQLiteLogStorage.Access) throws {
        let encoder = JSONEncoder.moth()
        // New entries are encoded upfront so an encoding error reaches the caller
        let newRows = try self.encodedRows(of: entries, with: encoder)

        do {
            try self.withDatabase(access) { connection in
                // The buffer is encoded only once the database is open and goes first to keep order
                let buffered = self.pending.map { stored in return stored.entry }
                let rows = try self.encodedRows(of: buffered, with: encoder) + newRows

                try connection.transaction { () throws(SQLiteError) in
                    for row in rows {
                        try self.insert(row.entry, payload: row.payload, into: connection)
                    }
                }
            }
        } catch {
            // Without a pause after a disk error every new append would rewrite the whole buffer
            if error is SQLiteLogStorage.UnavailableError == false {
                self.lastFailure = self.now()
            }

            // Entries are not lost on an unavailable database or a disk error
            self.buffer(entries)

            return
        }

        self.pending.removeAll()
        self.lastFailure = nil
    }

    /// Runs the action on the database, recreating a corrupted database and retrying once
    func withDatabase<T>(
        _ access: SQLiteLogStorage.Access,
        _ body: (SQLiteConnection) throws -> T
    ) throws -> T {
        do {
            return try body(try self.connection(for: access))
        } catch let error as SQLiteError where error.isCorruption {
            do {
                self.setAsideCorruptedDatabase()

                return try body(try self.openedConnection())
            } catch {
                // A second error does not recover again so corruption cannot loop the write
                self.connection?.close()
                self.connection = nil
                self.lastFailure = self.now()

                throw SQLiteLogStorage.UnavailableError()
            }
        }
    }

    /// Runs the action on the database, or the buffer action while the database is unavailable
    func withDatabaseOrBuffer<T>(
        _ database: (SQLiteConnection) throws -> T,
        buffer: () -> T
    ) throws -> T {
        do {
            return try self.withDatabase(SQLiteLogStorage.Access.read, database)
        } catch is SQLiteLogStorage.UnavailableError {
            return buffer()
        }
    }
}

// MARK: - Connection

private extension SQLiteLogStorage {
    /// Open connection, opening the database if the access allows it, corruption is rethrown
    func connection(for access: SQLiteLogStorage.Access) throws -> SQLiteConnection {
        guard self.isAllowed(access) else {
            throw SQLiteLogStorage.UnavailableError()
        }

        do throws(SQLiteError) {
            return try self.openedConnection()
        } catch where error.isCorruption {
            throw error
        } catch {
            self.lastFailure = self.now()

            throw SQLiteLogStorage.UnavailableError()
        }
    }

    /// Checks whether the access may use the database after the last failure
    func isAllowed(_ access: SQLiteLogStorage.Access) -> Bool {
        guard let lastFailure = self.lastFailure else {
            return true
        }

        switch access {
        case .read:
            return self.connection != nil

        case .write:
            let elapsed = self.now().timeIntervalSince(lastFailure)

            // A clock set backwards must not disable retries forever
            return elapsed < .zero || elapsed >= SQLiteLogStorage.retryInterval

        case .reopen:
            return true
        }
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
        self.pending.append(
            entries,
            firstSeq: self.nextPendingSeq,
            limit: SQLiteLogStorage.pendingLimit
        )
        self.nextPendingSeq += Int64(entries.count)
    }
}

// MARK: - Corrupted Database

private extension SQLiteLogStorage {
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
