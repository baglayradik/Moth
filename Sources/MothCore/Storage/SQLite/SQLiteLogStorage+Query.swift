// MARK: - Команды

extension SQLiteLogStorage {
    /// Команда выборки страницы записей по запросу
    static func entriesCommand(for query: LogQuery) -> SQLiteCommand {
        let filter = SQLiteLogStorage.filter(for: query)
        let sql = [
            Constants.selectPayloads,
            filter.sql,
            SQLiteLogStorage.ordering(query.order),
            Constants.page,
        ].joined(separator: Constants.separator)

        let values = filter.values + SQLiteLogStorage.pageValues(of: query)

        return SQLiteCommand(sql: sql, values: values)
    }

    /// Команда выборки страницы после курсора в порядке запроса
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
        let sql = [
            Constants.selectPageRows,
            filter.sql,
            SQLiteLogStorage.ordering(query.order),
            Constants.limit,
        ].joined(separator: Constants.separator)

        return SQLiteCommand(sql: sql, values: filter.values + [.integer(Int64(limit))])
    }

    /// Команда подсчёта записей по фильтрам запроса
    static func countCommand(for query: LogQuery) -> SQLiteCommand {
        let filter = SQLiteLogStorage.filter(for: query)
        let sql = [Constants.selectCount, filter.sql].joined(separator: Constants.separator)

        return SQLiteCommand(sql: sql, values: filter.values)
    }

    /// Команда удаления записей по фильтрам запроса
    static func removeCommand(for query: LogQuery) -> SQLiteCommand {
        let filter = SQLiteLogStorage.filter(for: query)
        let sql = [Constants.delete, filter.sql].joined(separator: Constants.separator)

        return SQLiteCommand(sql: sql, values: filter.values)
    }
}

// MARK: - Порядок и страница

private extension SQLiteLogStorage {
    /// Порядок записей, при равных датах по порядку вставки
    static func ordering(_ order: LogOrder) -> String {
        switch order {
        case .newestFirst:
            return Constants.newestFirst

        case .oldestFirst:
            return Constants.oldestFirst
        }
    }

    /// Записи после курсора в порядке запроса: дальше по дате, при равной дате – по номеру вставки
    static func afterCondition(_ cursor: LogCursor, order: LogOrder) -> SQLiteCommand {
        let date = SQLiteValue.real(cursor.date)
        let sql = order == .newestFirst ? Constants.beforeCondition : Constants.afterCondition

        return SQLiteCommand(sql: sql, values: [date, date, .integer(cursor.seq)])
    }

    /// Параметры LIMIT и OFFSET, без лимита – -1, отрицательные значения считаются нулём
    static func pageValues(of query: LogQuery) -> [SQLiteValue] {
        let limit = query.limit.map { limit in return Swift.max(limit, .zero) } ?? Constants.noLimit
        let offset = Swift.max(query.offset, .zero)

        return [.integer(Int64(limit)), .integer(Int64(offset))]
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Выборка сохранённых записей
        static let selectPayloads = "SELECT payload FROM entries"

        /// Выборка строк страницы выгрузки с позицией каждой записи
        static let selectPageRows = "SELECT seq, date, payload FROM entries"

        /// Записи после курсора по дате и номеру вставки
        static let afterCondition = "(date > ? OR (date = ? AND seq > ?))"

        /// Записи до курсора по дате и номеру вставки, для порядка от новых к старым
        static let beforeCondition = "(date < ? OR (date = ? AND seq < ?))"

        /// Лимит страницы выгрузки
        static let limit = "LIMIT ?"

        /// Подсчёт записей
        static let selectCount = "SELECT COUNT(*) FROM entries"

        /// Удаление записей
        static let delete = "DELETE FROM entries"

        /// Разделитель частей команды
        static let separator = " "

        /// Сначала новые, при равных датах – вставленные позже
        static let newestFirst = "ORDER BY date DESC, rowid DESC"

        /// Сначала старые, при равных датах – вставленные раньше, rowid – это seq
        static let oldestFirst = "ORDER BY date ASC, rowid ASC"

        /// Страница выборки
        static let page = "LIMIT ? OFFSET ?"

        /// Значение LIMIT без ограничения
        static let noLimit = -1
    }
}
