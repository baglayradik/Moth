import Foundation
import SQLite3

/// Ошибка SQLite с кодом и текстом
struct SQLiteError: Error {
    /// Код результата SQLite
    let code: Int32

    /// Текст ошибки от SQLite
    let message: String

    /// Признак повреждённого файла базы или файла, который не является базой
    var isCorruption: Bool {
        let primaryCode = self.code & Constants.primaryCodeMask

        return primaryCode == SQLITE_CORRUPT || primaryCode == SQLITE_NOTADB
    }
}

extension SQLiteError {
    /// Создаёт ошибку по коду и тексту последней ошибки соединения
    init(code: Int32, database: OpaquePointer?) {
        self.code = code
        self.message = database.map { database in
            return String(cString: sqlite3_errmsg(database))
        } ?? String(cString: sqlite3_errstr(code))
    }
}

// MARK: - Константы

private extension SQLiteError {
    enum Constants {
        /// Маска основного кода в расширенном коде результата
        static let primaryCodeMask: Int32 = 0xFF
    }
}
