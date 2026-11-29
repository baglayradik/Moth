import Foundation

// MARK: - Условие выборки

extension SQLiteLogStorage {
    /// Условие WHERE по фильтрам запроса и дополнительному условию, без них условие пустое
    static func filter(for query: LogQuery, and extra: SQLiteCommand? = nil) -> SQLiteCommand {
        let conditions = SQLiteLogStorage.conditions(for: query) + [extra].compactMap { extra in
            return extra
        }

        guard conditions.isEmpty == false else {
            return SQLiteCommand(sql: String(), values: [])
        }

        let sql = conditions
            .map { condition in return condition.sql }
            .joined(separator: Constants.and)

        return SQLiteCommand(
            sql: Constants.where + sql,
            values: conditions.flatMap { condition in return condition.values }
        )
    }
}

// MARK: - Отдельные условия

private extension SQLiteLogStorage {
    /// Условия по каждому заданному фильтру, поиск по тексту идёт последним как самый дорогой
    static func conditions(for query: LogQuery) -> [SQLiteCommand] {
        let conditions = [
            query.categories.map(SQLiteLogStorage.categoryCondition),
            query.levels.map(SQLiteLogStorage.levelCondition),
            query.problemsOnly ? SQLiteLogStorage.problemsCondition() : nil,
            query.launchID.map(SQLiteLogStorage.launchCondition),
            query.minDuration.map(SQLiteLogStorage.durationCondition),
            query.since.map(SQLiteLogStorage.sinceCondition),
            query.until.map(SQLiteLogStorage.untilCondition),
            query.normalizedText.map(SQLiteLogStorage.textCondition),
        ]

        return conditions.compactMap { condition in return condition }
    }

    /// Записи нужных категорий
    static func categoryCondition(_ categories: Set<LogCategory>) -> SQLiteCommand {
        let values = categories.map { category in return SQLiteValue.text(category.rawValue) }

        let sql = SQLiteLogStorage.inList(Constants.categoryColumn, values)

        return SQLiteCommand(sql: sql, values: values)
    }

    /// Записи нужных уровней
    static func levelCondition(_ levels: Set<LogLevel>) -> SQLiteCommand {
        let values = levels.map { level in return SQLiteValue.integer(Int64(level.ordinal)) }

        let sql = SQLiteLogStorage.inList(Constants.levelColumn, values)

        return SQLiteCommand(sql: sql, values: values)
    }

    /// Только предупреждения и ошибки
    static func problemsCondition() -> SQLiteCommand {
        let warning = SQLiteValue.integer(Int64(LogLevel.warning.ordinal))

        return SQLiteCommand(sql: Constants.problemsCondition, values: [warning])
    }

    /// Записи одного запуска
    static func launchCondition(_ launchID: UUID) -> SQLiteCommand {
        return SQLiteCommand(sql: Constants.launchCondition, values: [.text(launchID.uuidString)])
    }

    /// Записи с длительностью запроса не меньше заданной, без длительности не проходят
    static func durationCondition(_ minDuration: TimeInterval) -> SQLiteCommand {
        return SQLiteCommand(
            sql: Constants.durationCondition,
            values: [.real(minDuration)]
        )
    }

    /// Записи не раньше даты
    static func sinceCondition(_ since: Date) -> SQLiteCommand {
        let value = SQLiteValue.real(since.timeIntervalSince1970)

        return SQLiteCommand(sql: Constants.sinceCondition, values: [value])
    }

    /// Записи раньше даты
    static func untilCondition(_ until: Date) -> SQLiteCommand {
        let value = SQLiteValue.real(until.timeIntervalSince1970)

        return SQLiteCommand(sql: Constants.untilCondition, values: [value])
    }

    /// Условие «столбец IN (?, …)» по числу значений, пустой список ничего не выбирает
    static func inList(_ column: String, _ values: [SQLiteValue]) -> String {
        let placeholders = Array(repeating: Constants.placeholder, count: values.count)
            .joined(separator: Constants.listSeparator)

        return column + Constants.inOpening + placeholders + Constants.inClosing
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Начало условия выборки
        static let `where` = "WHERE "

        /// Связка условий выборки
        static let and = " AND "

        /// Столбец категории
        static let categoryColumn = "category"

        /// Столбец уровня
        static let levelColumn = "level"

        /// Параметр команды
        static let placeholder = "?"

        /// Начало списка IN
        static let inOpening = " IN ("

        /// Конец списка IN
        static let inClosing = ")"

        /// Разделитель элементов списка IN
        static let listSeparator = ", "

        /// Только предупреждения и ошибки
        static let problemsCondition = "level >= ?"

        /// Записи запуска
        static let launchCondition = "launch_id = ?"

        /// Длительность запроса не меньше заданной
        static let durationCondition = "duration >= ?"

        /// Нижняя граница даты включительно
        static let sinceCondition = "date >= ?"

        /// Верхняя граница даты не включительно
        static let untilCondition = "date < ?"
    }
}
