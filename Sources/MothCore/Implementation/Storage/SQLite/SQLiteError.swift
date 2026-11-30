import Foundation
import SQLite3

/// SQLite error with a code and a message
struct SQLiteError: Error {
    /// SQLite result code
    let code: Int32

    /// Error message from SQLite
    let message: String

    /// Whether the database file is corrupted or is not a database
    var isCorruption: Bool {
        let primaryCode = self.code & Constants.primaryCodeMask

        return primaryCode == SQLITE_CORRUPT || primaryCode == SQLITE_NOTADB
    }
}

extension SQLiteError {
    /// Creates an error from the code and the connection's last error message
    init(code: Int32, database: OpaquePointer?) {
        self.code = code
        self.message = database.map { database in
            return String(cString: sqlite3_errmsg(database))
        } ?? String(cString: sqlite3_errstr(code))
    }
}

// MARK: - Constants

private extension SQLiteError {
    enum Constants {
        /// Mask of the primary code in an extended result code
        static let primaryCodeMask: Int32 = 0xFF
    }
}
