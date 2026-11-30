import Foundation
import SQLite3

/// Query result row, readable only inside the row handler
struct SQLiteRow {
    /// Statement whose current result row is read
    let statement: OpaquePointer

    /// Integer from the column
    func integer(_ index: Int32) -> Int64 {
        return sqlite3_column_int64(self.statement, index)
    }

    /// Floating-point number from the column
    func real(_ index: Int32) -> Double {
        return sqlite3_column_double(self.statement, index)
    }

    /// Text from the column, NULL is an empty string
    func text(_ index: Int32) -> String {
        guard let text = sqlite3_column_text(self.statement, index) else {
            return String()
        }

        let size = Int(sqlite3_column_bytes(self.statement, index))
        return String(decoding: UnsafeBufferPointer(start: text, count: size), as: UTF8.self)
    }

    /// Binary data from the column, NULL is empty data
    func blob(_ index: Int32) -> Data {
        guard let bytes = sqlite3_column_blob(self.statement, index) else {
            return Data()
        }

        let size = Int(sqlite3_column_bytes(self.statement, index))
        return Data(bytes: bytes, count: size)
    }
}
