import Foundation

/// Позиция записи в порядке выгрузки: дата и номер вставки, страница начинается после неё
struct LogCursor: Hashable, Sendable {
    /// Дата записи в секундах от 1970 года, в том виде, в каком её хранит хранилище
    let date: TimeInterval

    /// Номер вставки записи, при равных датах раньше идёт вставленная раньше
    let seq: Int64
}

// MARK: - Comparable

extension LogCursor: Comparable {
    /// Сравнивает позиции сначала по дате, затем по номеру вставки
    static func < (lhs: LogCursor, rhs: LogCursor) -> Bool {
        return (lhs.date, lhs.seq) < (rhs.date, rhs.seq)
    }
}

/// Страница выгрузки от старых к новым
struct LogPage: Sendable {
    /// Записи страницы
    let entries: [LogEntry]

    /// Курсор следующей страницы, nil – записи кончились
    let next: LogCursor?
}

/// Запись в памяти вместе с номером вставки
struct StoredEntry: Sendable {
    /// Номер вставки, растёт с каждой записью и не меняется при удалении других
    let seq: Int64

    /// Сама запись
    let entry: LogEntry

    /// Позиция записи в порядке выгрузки
    var cursor: LogCursor {
        return LogCursor(date: self.entry.date.timeIntervalSince1970, seq: self.seq)
    }
}

// MARK: - Страница из массива

extension Array where Element == StoredEntry {
    /// Страница записей под фильтры после курсора, без учёта порядка, лимита и сдвига запроса
    func page(matching query: LogQuery, after cursor: LogCursor?, limit: Int) -> LogPage {
        let rows = self
            .filter { stored in
                let isAfter = cursor.map { cursor in return stored.cursor > cursor } ?? true

                return isAfter && query.matches(stored.entry)
            }
            .sorted { lhs, rhs in return lhs.cursor < rhs.cursor }
            .prefix(Swift.max(limit, 1))

        let next = rows.count < limit ? nil : rows.last?.cursor

        return LogPage(entries: rows.map { stored in return stored.entry }, next: next)
    }
}
