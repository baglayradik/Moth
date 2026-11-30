import Foundation
import SQLite3

/// SQLite statement parameter value
enum SQLiteValue {
    /// Integer
    case integer(Int64)

    /// Floating-point number
    case real(Double)

    /// UTF-8 text
    case text(String)

    /// Binary data
    case blob(Data)

    /// No value
    case null

    /// Binds the value to a statement parameter as a copy and returns the SQLite code
    func bind(to statement: OpaquePointer, at index: Int32) -> Int32 {
        switch self {
        case let .integer(value):
            return sqlite3_bind_int64(statement, index, value)

        case let .real(value):
            return sqlite3_bind_double(statement, index, value)

        case let .text(value):
            let size = Int32(value.utf8.count)

            return sqlite3_bind_text(
                statement,
                index,
                value,
                size,
                Constants.transient
            )

        case let .blob(value):
            // Empty data is bound as an empty blob, not NULL
            guard value.isEmpty == false else {
                return sqlite3_bind_zeroblob(statement, index, .zero)
            }

            return value.withUnsafeBytes { bytes in
                let size = Int32(bytes.count)

                return sqlite3_bind_blob(
                    statement,
                    index,
                    bytes.baseAddress,
                    size,
                    Constants.transient
                )
            }

        case .null:
            return sqlite3_bind_null(statement, index)
        }
    }
}

// MARK: - Constants

private extension SQLiteValue {
    enum Constants {
        /// SQLITE_TRANSIENT destructor that makes SQLite copy the parameter data
        static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    }
}
