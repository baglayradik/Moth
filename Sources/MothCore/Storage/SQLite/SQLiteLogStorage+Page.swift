import Foundation

// MARK: - Страница выгрузки

extension SQLiteLogStorage {
    /// Страница записей после курсора, JSON разбирается вне актора, как и в обычной выборке
    nonisolated func page(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) async throws -> LogPage {
        switch try await self.pageRows(matching: query, after: cursor, limit: limit) {
        case let .stored(rows):
            let decoder = JSONDecoder.moth()
            // Курсор берётся по прочитанным строкам, испорченная запись не обрывает выгрузку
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

// MARK: - Строки страницы

extension SQLiteLogStorage {
    /// Строка страницы выгрузки: позиция записи и её JSON
    struct PageRow: Sendable {
        /// Позиция записи в порядке выгрузки
        let cursor: LogCursor

        /// JSON записи
        let payload: Data
    }

    /// Строки страницы: из базы с позициями или записи буфера, пока база недоступна
    enum PageRows: Sendable {
        /// Строки из базы
        case stored([PageRow])

        /// Записи буфера
        case buffered([LogEntry])
    }

    /// Строки страницы без разбора JSON, при недоступной базе – весь буфер одной страницей
    func pageRows(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) throws -> PageRows {
        let statement = SQLiteLogStorage.pageCommand(for: query, after: cursor, limit: limit)

        do {
            let rows = try self.withDatabase(retryingOpenAfter: nil) { connection in
                return try connection.query(statement.sql, statement.values) { row in
                    let cursor = LogCursor(
                        date: row.real(Constants.dateColumn),
                        seq: row.integer(Constants.seqColumn)
                    )

                    return PageRow(cursor: cursor, payload: row.blob(Constants.payloadColumn))
                }
            }

            return PageRows.stored(rows)
        } catch is SQLiteLogStorage.UnavailableError {
            // shortcut: сбой базы посреди выгрузки обрезает её конец, дать буферу seq, если важно
            guard cursor == nil else {
                return PageRows.buffered([])
            }

            var bufferQuery = query
            bufferQuery.order = .oldestFirst
            bufferQuery.limit = nil
            bufferQuery.offset = .zero

            return PageRows.buffered(self.pending.applying(bufferQuery))
        }
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Столбец номера вставки в строке страницы
        static let seqColumn: Int32 = 0

        /// Столбец даты в строке страницы
        static let dateColumn: Int32 = 1

        /// Столбец JSON записи в строке страницы
        static let payloadColumn: Int32 = 2
    }
}
