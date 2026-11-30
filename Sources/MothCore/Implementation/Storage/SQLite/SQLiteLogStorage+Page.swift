import Foundation

// MARK: - Export Page

extension SQLiteLogStorage {
    /// Page of entries after the cursor, decoding JSON off the actor like a regular select
    nonisolated func page(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) async throws -> LogPage {
        switch try await self.pageRows(matching: query, after: cursor, limit: limit) {
        case let .stored(rows):
            let decoder = JSONDecoder.moth()
            // The cursor comes from the read rows so a broken entry does not stop the export
            let entries = rows.compactMap { row in
                return try? decoder.decode(LogEntry.self, from: row.payload)
            }
            let next = rows.count < limit ? nil : rows.last?.cursor

            return LogPage(entries: entries, next: next)

        case let .buffered(entries):
            return LogPage(entries: entries, next: nil)
        }
    }
}

// MARK: - Page Rows

extension SQLiteLogStorage {
    /// Export page row with the entry position and its JSON
    struct PageRow: Sendable {
        /// Entry position in export order
        let cursor: LogCursor

        /// Entry JSON
        let payload: Data
    }

    /// Page rows without JSON decoding, one buffered page if the database is unavailable
    func pageRows(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) throws -> Rows<PageRow> {
        let statement = SQLiteLogStorage.pageCommand(for: query, after: cursor, limit: limit)

        return try self.withDatabaseOrBuffer { connection in
            let rows = try connection.query(statement.sql, statement.values) { row in
                let cursor = LogCursor(
                    date: row.real(Constants.dateColumn),
                    seq: row.integer(Constants.seqColumn)
                )

                return PageRow(cursor: cursor, payload: row.blob(Constants.payloadColumn))
            }

            return Rows<PageRow>.stored(rows)
        } buffer: {
            // shortcut: a database failure mid-export cuts its tail, give the buffer seq if needed
            guard cursor == nil else {
                return Rows<PageRow>.buffered([])
            }

            var bufferQuery = query
            bufferQuery.limit = limit
            bufferQuery.offset = .zero

            return Rows<PageRow>.buffered(self.pending.applying(bufferQuery))
        }
    }
}

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Insertion number column in a page row
        static let seqColumn: Int32 = 0

        /// Date column in a page row
        static let dateColumn: Int32 = 1

        /// Entry JSON column in a page row
        static let payloadColumn: Int32 = 2
    }
}
