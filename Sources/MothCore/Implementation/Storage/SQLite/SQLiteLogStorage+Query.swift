// MARK: - Commands

extension SQLiteLogStorage {
    /// Command that selects a page of entries for the query
    static func entriesCommand(for query: LogQuery) -> SQLiteCommand {
        let filter = SQLiteLogStorage.filter(for: query)
        let sql = SQLiteLogStorage.sql(
            Constants.selectPayloads,
            filter.sql,
            SQLiteLogStorage.ordering(query.order),
            Constants.page
        )

        let values = filter.values + SQLiteLogStorage.pageValues(of: query)

        return SQLiteCommand(sql: sql, values: values)
    }

    /// Command that selects a page after the cursor in query order
    static func pageCommand(
        for query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) -> SQLiteCommand {
        let filter = SQLiteLogStorage.filter(
            for: query,
            and: cursor.map { cursor in
                return SQLiteLogStorage.afterCondition(cursor, order: query.order)
            }
        )
        let sql = SQLiteLogStorage.sql(
            Constants.selectPageRows,
            filter.sql,
            SQLiteLogStorage.ordering(query.order),
            Constants.limit
        )

        return SQLiteCommand(sql: sql, values: filter.values + [.integer(Int64(limit))])
    }

    /// Counts entries matching the query filters
    static func count(
        matching query: LogQuery,
        in connection: SQLiteConnection
    ) throws(SQLiteError) -> Int {
        let filter = SQLiteLogStorage.filter(for: query)
        let counts = try connection.query(
            SQLiteLogStorage.sql(Constants.selectCount, filter.sql),
            filter.values
        ) { row in
            return row.integer(.zero)
        }

        return Int(counts.first ?? .zero)
    }

    /// Command that deletes entries matching the query filters
    static func removeCommand(for query: LogQuery) -> SQLiteCommand {
        let filter = SQLiteLogStorage.filter(for: query)
        let sql = SQLiteLogStorage.sql(Constants.delete, filter.sql)

        return SQLiteCommand(sql: sql, values: filter.values)
    }

    /// Command text from its parts separated by spaces, skipping empty ones
    static func sql(_ parts: String...) -> String {
        return parts
            .filter { part in return part.isEmpty == false }
            .joined(separator: Constants.separator)
    }
}

// MARK: - Order and Page

private extension SQLiteLogStorage {
    /// Entry order, by insertion order on equal dates
    static func ordering(_ order: LogOrder) -> String {
        switch order {
        case .newestFirst:
            return Constants.newestFirst

        case .oldestFirst:
            return Constants.oldestFirst
        }
    }

    /// Entries after the cursor in query order, by date and then by insertion number
    static func afterCondition(_ cursor: LogCursor, order: LogOrder) -> SQLiteCommand {
        let date = SQLiteValue.real(cursor.date)
        let sql = order == .newestFirst ? Constants.beforeCondition : Constants.afterCondition

        return SQLiteCommand(sql: sql, values: [date, date, .integer(cursor.seq)])
    }

    /// LIMIT and OFFSET parameters, -1 for no limit and negative values as zero
    static func pageValues(of query: LogQuery) -> [SQLiteValue] {
        let limit = query.limit.map { limit in return Swift.max(limit, .zero) } ?? Constants.noLimit
        let offset = Swift.max(query.offset, .zero)

        return [.integer(Int64(limit)), .integer(Int64(offset))]
    }
}

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Selects stored entries
        static let selectPayloads = "SELECT payload FROM entries"

        /// Selects export page rows with each entry's position
        static let selectPageRows = "SELECT seq, date, payload FROM entries"

        /// Entries after the cursor by date and insertion number
        static let afterCondition = "(date > ? OR (date = ? AND seq > ?))"

        /// Entries before the cursor by date and insertion number, for newest-first order
        static let beforeCondition = "(date < ? OR (date = ? AND seq < ?))"

        /// Export page limit
        static let limit = "LIMIT ?"

        /// Counts entries
        static let selectCount = "SELECT COUNT(*) FROM entries"

        /// Deletes entries
        static let delete = "DELETE FROM entries"

        /// Separator between command parts
        static let separator = " "

        /// Newest first, later inserts first on equal dates
        static let newestFirst = "ORDER BY date DESC, rowid DESC"

        /// Oldest first, earlier inserts first on equal dates, rowid is seq
        static let oldestFirst = "ORDER BY date ASC, rowid ASC"

        /// Select page
        static let page = "LIMIT ? OFFSET ?"

        /// LIMIT value for no limit
        static let noLimit = -1
    }
}
