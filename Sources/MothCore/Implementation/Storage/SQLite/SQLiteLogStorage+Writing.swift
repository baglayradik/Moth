import Foundation

// MARK: - Writing

extension SQLiteLogStorage {
    /// Inserts an entry and its search text, skipping a duplicate ID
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

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Inserts an entry unless its ID already exists
        static let insertEntry = """
            INSERT OR IGNORE INTO entries (id, date, launch_id, level, category, payload, duration)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """

        /// Inserts search text under the entry row number
        static let insertSearchText = "INSERT INTO entries_fts (rowid, search_text) VALUES (?, ?)"
    }
}
