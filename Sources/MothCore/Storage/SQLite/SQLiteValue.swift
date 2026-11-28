import Foundation
import SQLite3

/// Значение параметра команды SQLite
enum SQLiteValue {
    /// Целое число
    case integer(Int64)

    /// Число с плавающей точкой
    case real(Double)

    /// Текст в UTF-8
    case text(String)

    /// Двоичные данные
    case blob(Data)

    /// Отсутствие значения
    case null

    /// Привязывает значение к параметру команды с копией данных и возвращает код SQLite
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
            // Пустые данные привязываются пустым blob, а не NULL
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

// MARK: - Константы

private extension SQLiteValue {
    enum Constants {
        /// Деструктор SQLITE_TRANSIENT, с ним SQLite копирует данные параметра
        static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    }
}
