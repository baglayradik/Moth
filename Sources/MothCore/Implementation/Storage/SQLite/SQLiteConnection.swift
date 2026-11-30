import Foundation
import SQLite3

/// SQLite database connection owned by one actor
final class SQLiteConnection {
    /// Pointer to the open database
    private let database: OpaquePointer

    /// Whether the connection is closed and must no longer be used
    private var isClosed = false

    /// Statements prepared once for repeated use, keyed by command text
    private var cachedStatements: [String: OpaquePointer] = [:]

    /// Opens the database at the file URL and creates it if the file is missing
    init(url: URL) throws(SQLiteError) {
        var database: OpaquePointer?
        let code = sqlite3_open_v2(
            url.path,
            &database,
            SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE,
            nil
        )

        guard code == SQLITE_OK, let database else {
            let error = SQLiteError(code: code, database: database)
            // SQLite allocates a connection even when opening fails so it must be closed
            sqlite3_close_v2(database)
            throw error
        }

        self.database = database
        // While another connection holds the lock a write waits instead of failing with SQLITE_BUSY
        sqlite3_busy_timeout(database, Constants.busyTimeout)
    }

    deinit {
        self.close()
    }

    /// Closes the database right away without waiting for the connection to be released
    func close() {
        guard self.isClosed == false else {
            return
        }

        self.isClosed = true
        self.cachedStatements.values.forEach { statement in sqlite3_finalize(statement) }
        self.cachedStatements.removeAll()
        sqlite3_close_v2(self.database)
    }

    /// Row ID of the last inserted row
    var lastInsertRowID: Int64 {
        return sqlite3_last_insert_rowid(self.database)
    }

    /// Number of rows changed by the last command
    var changes: Int {
        return Int(sqlite3_changes(self.database))
    }

    /// Executes one or more commands without parameters
    func execute(_ sql: String) throws(SQLiteError) {
        try self.check(sqlite3_exec(self.database, sql, nil, nil, nil))
    }

    /// Runs a command with parameters that returns no rows
    func run(_ sql: String, _ values: [SQLiteValue]) throws(SQLiteError) {
        let statement = try self.prepared(sql, values)
        defer { sqlite3_finalize(statement) }

        try self.check(sqlite3_step(statement), expected: SQLITE_DONE)
    }

    /// Runs a command with parameters prepared once and kept until closing
    func runCached(_ sql: String, _ values: [SQLiteValue]) throws(SQLiteError) {
        let statement = try self.cachedStatement(sql)
        defer {
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)
        }

        try self.bind(values, to: statement)
        try self.check(sqlite3_step(statement), expected: SQLITE_DONE)
    }

    /// Runs a query with parameters and maps each result row to a value
    func query<T>(
        _ sql: String,
        _ values: [SQLiteValue],
        row: (SQLiteRow) -> T
    ) throws(SQLiteError) -> [T] {
        let statement = try self.prepared(sql, values)
        defer { sqlite3_finalize(statement) }

        var rows: [T] = []

        while true {
            let code = sqlite3_step(statement)

            guard code == SQLITE_ROW else {
                try self.check(code, expected: SQLITE_DONE)

                return rows
            }

            rows.append(row(SQLiteRow(statement: statement)))
        }
    }

    /// Runs the actions in one transaction and rolls it back on error
    func transaction(_ body: () throws(SQLiteError) -> Void) throws(SQLiteError) {
        try self.execute(Constants.begin)

        do throws(SQLiteError) {
            try body()
            try self.execute(Constants.commit)
        } catch {
            // A rollback error must not hide the original error
            try? self.execute(Constants.rollback)
            throw error
        }
    }
}

// MARK: - Commands

private extension SQLiteConnection {
    /// Prepares a statement and binds parameters to it in order
    func prepared(_ sql: String, _ values: [SQLiteValue]) throws(SQLiteError) -> OpaquePointer {
        let statement = try self.preparedStatement(sql)

        do throws(SQLiteError) {
            try self.bind(values, to: statement)
        } catch {
            sqlite3_finalize(statement)
            throw error
        }

        return statement
    }

    /// Cached prepared statement, prepared on first use
    func cachedStatement(_ sql: String) throws(SQLiteError) -> OpaquePointer {
        if let statement = self.cachedStatements[sql] {
            return statement
        }

        let statement = try self.preparedStatement(sql)
        self.cachedStatements[sql] = statement

        return statement
    }

    /// Prepares a statement without parameters
    func preparedStatement(_ sql: String) throws(SQLiteError) -> OpaquePointer {
        var statement: OpaquePointer?
        try self.check(sqlite3_prepare_v2(
            self.database,
            sql,
            Constants.nullTerminatedLength,
            &statement,
            nil
        ))

        guard let statement else {
            // Empty SQL text yields no statement
            throw SQLiteError(code: SQLITE_MISUSE, database: self.database)
        }

        return statement
    }

    /// Binds parameters to the statement in order
    func bind(_ values: [SQLiteValue], to statement: OpaquePointer) throws(SQLiteError) {
        for (offset, value) in values.enumerated() {
            let code = value.bind(to: statement, at: Int32(offset + Constants.firstParameterIndex))

            guard code == SQLITE_OK else {
                throw SQLiteError(code: code, database: self.database)
            }
        }
    }

    /// Throws if the result code does not match the expected one
    func check(_ code: Int32, expected: Int32 = SQLITE_OK) throws(SQLiteError) {
        guard code == expected else {
            throw SQLiteError(code: code, database: self.database)
        }
    }
}

// MARK: - Constants

private extension SQLiteConnection {
    enum Constants {
        /// Transaction start
        static let begin = "BEGIN"

        /// Transaction commit
        static let commit = "COMMIT"

        /// Transaction rollback
        static let rollback = "ROLLBACK"

        /// Command text length that SQLite finds by the null terminator
        static let nullTerminatedLength: Int32 = -1

        /// Index of the first statement parameter in SQLite
        static let firstParameterIndex = 1

        /// Milliseconds to wait for a busy database
        static let busyTimeout: Int32 = 2000
    }
}
