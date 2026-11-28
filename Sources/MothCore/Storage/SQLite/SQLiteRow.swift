import Foundation
import SQLite3

/// Строка результата запроса, читается только внутри обработчика строки
struct SQLiteRow {
    /// Команда, на строке результата которой стоит курсор
    let statement: OpaquePointer

    /// Целое число из столбца
    func integer(_ index: Int32) -> Int64 {
        return sqlite3_column_int64(self.statement, index)
    }

    /// Число с плавающей точкой из столбца
    func real(_ index: Int32) -> Double {
        return sqlite3_column_double(self.statement, index)
    }

    /// Текст из столбца, NULL – пустая строка
    func text(_ index: Int32) -> String {
        guard let text = sqlite3_column_text(self.statement, index) else {
            return String()
        }

        let size = Int(sqlite3_column_bytes(self.statement, index))
        return String(decoding: UnsafeBufferPointer(start: text, count: size), as: UTF8.self)
    }

    /// Двоичные данные из столбца, NULL – пустые данные
    func blob(_ index: Int32) -> Data {
        guard let bytes = sqlite3_column_blob(self.statement, index) else {
            return Data()
        }

        let size = Int(sqlite3_column_bytes(self.statement, index))
        return Data(bytes: bytes, count: size)
    }
}
