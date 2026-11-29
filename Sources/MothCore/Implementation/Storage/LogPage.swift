import Foundation

/// Позиция записи в порядке запроса, страница начинается после неё, снаружи курсор непрозрачен
/// Курсор годен только для того запроса, которым получен, это не проверяется
package struct LogCursor: Hashable, Sendable {
    /// Дата записи в секундах от 1970 года, в том виде, в каком её хранит хранилище
    let date: TimeInterval

    /// Номер вставки записи, при равных датах раньше идёт вставленная раньше
    let seq: Int64
}

// MARK: - Порядок

extension LogCursor {
    /// Лежит ли позиция дальше другой в указанном порядке, сначала по дате, затем по вставке
    func isAfter(_ other: LogCursor, in order: LogOrder) -> Bool {
        switch order {
        case .newestFirst:
            return (self.date, self.seq) < (other.date, other.seq)

        case .oldestFirst:
            return (self.date, self.seq) > (other.date, other.seq)
        }
    }
}

/// Страница записей в порядке запроса
package struct LogPage: Sendable {
    /// Записи страницы
    package let entries: [LogEntry]

    /// Курсор следующей страницы, nil – записи кончились
    package let next: LogCursor?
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
    /// Страница записей под фильтры после курсора в порядке запроса, без его лимита и сдвига
    func page(matching query: LogQuery, after cursor: LogCursor?, limit: Int) -> LogPage {
        let order = query.order
        let rows = self
            .filter { stored in
                let isAfter = cursor.map { cursor in
                    return stored.cursor.isAfter(cursor, in: order)
                } ?? true

                return isAfter && query.matches(stored.entry)
            }
            .sorted { lhs, rhs in
                return rhs.cursor.isAfter(lhs.cursor, in: order)
            }
            .prefix(Swift.max(limit, 1))

        let next = rows.count < limit ? nil : rows.last?.cursor

        return LogPage(entries: rows.map { stored in return stored.entry }, next: next)
    }
}
