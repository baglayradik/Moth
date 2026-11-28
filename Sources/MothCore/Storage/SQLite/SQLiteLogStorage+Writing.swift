import Foundation

// MARK: - Запись

extension SQLiteLogStorage {
    /// Вставляет запись и её текст для поиска, повторный идентификатор пропускается
    func insert(
        _ entry: LogEntry,
        payload: Data,
        into connection: SQLiteConnection
    ) throws(SQLiteError) {
        try connection.runCached(
            Constants.insertEntry,
            [
                .text(entry.id.uuidString),
                .real(entry.date.timeIntervalSince1970),
                .text(entry.launchID.uuidString),
                .integer(Int64(entry.level.ordinal)),
                .text(entry.category.rawValue),
                .blob(payload),
                entry.network?.duration.map(SQLiteValue.real) ?? SQLiteValue.null,
            ]
        )

        guard connection.changes > .zero else {
            return
        }

        try connection.runCached(
            Constants.insertSearchText,
            [.integer(connection.lastInsertRowID), .text(LogQuery.searchText(of: entry))]
        )
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Вставка записи без повтора идентификатора
        static let insertEntry = """
            INSERT OR IGNORE INTO entries (id, date, launch_id, level, category, payload, duration)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """

        /// Вставка текста для поиска с номером строки записи
        static let insertSearchText = "INSERT INTO entries_fts (rowid, search_text) VALUES (?, ?)"
    }
}
