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

        case let .buffered(page):
            return page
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

    /// Page rows without JSON decoding, a buffered page if the database is unavailable
    func pageRows(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) throws -> Rows<PageRow, LogPage> {
        let statement = SQLiteLogStorage.pageCommand(for: query, after: cursor, limit: limit)

        // Buffer and database seqs differ, so a cursor from the other source ends paging
        return try self.withDatabaseOrBuffer { connection in
            if cursor?.isBuffered == true {
                return Rows<PageRow, LogPage>.stored([])
            }

            let rows = try connection.query(statement.sql, statement.values) { row in
                let cursor = LogCursor(
                    date: row.real(Constants.dateColumn),
                    seq: row.integer(Constants.seqColumn)
                )

                return PageRow(cursor: cursor, payload: row.blob(Constants.payloadColumn))
            }

            return Rows<PageRow, LogPage>.stored(rows)
        } buffer: {
            if cursor?.isBuffered == false {
                return Rows<PageRow, LogPage>.buffered(LogPage(entries: [], next: nil))
            }

            let page = self.pending.page(matching: query, after: cursor, limit: limit)

            return Rows<PageRow, LogPage>.buffered(page)
        }
    }
}

// MARK: - Cursor Source

private extension LogCursor {
    /// Whether the position comes from the buffer, whose seqs start below zero unlike rowids
    var isBuffered: Bool {
        return self.seq < .zero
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
