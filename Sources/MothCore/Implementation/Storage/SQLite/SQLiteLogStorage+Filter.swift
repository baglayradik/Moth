import Foundation

// MARK: - Filter

extension SQLiteLogStorage {
    /// WHERE clause from the query filters and an extra condition, empty without them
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

// MARK: - Single Conditions

private extension SQLiteLogStorage {
    /// Conditions for each set filter, with the costly text search last
    static func conditions(for query: LogQuery) -> [SQLiteCommand] {
        let conditions = [
            query.categories.map(SQLiteLogStorage.categoryCondition),
            query.levels.map(SQLiteLogStorage.levelCondition),
            query.launchID.map(SQLiteLogStorage.launchCondition),
            query.minDuration.map(SQLiteLogStorage.durationCondition),
            query.since.map(SQLiteLogStorage.sinceCondition),
            query.until.map(SQLiteLogStorage.untilCondition),
            query.normalizedText.map(SQLiteLogStorage.textCondition),
        ]

        return conditions.compactMap { condition in return condition }
    }

    /// Entries of the given categories
    static func categoryCondition(_ categories: Set<LogCategory>) -> SQLiteCommand {
        let values = categories.map { category in return SQLiteValue.text(category.rawValue) }

        let sql = SQLiteLogStorage.inList(Constants.categoryColumn, values)

        return SQLiteCommand(sql: sql, values: values)
    }

    /// Entries of the given levels
    static func levelCondition(_ levels: Set<LogLevel>) -> SQLiteCommand {
        let values = levels.map { level in return SQLiteValue.integer(Int64(level.ordinal)) }

        let sql = SQLiteLogStorage.inList(Constants.levelColumn, values)

        return SQLiteCommand(sql: sql, values: values)
    }

    /// Entries of one launch
    static func launchCondition(_ launchID: UUID) -> SQLiteCommand {
        return SQLiteCommand(sql: Constants.launchCondition, values: [.text(launchID.uuidString)])
    }

    /// Entries with a request duration at least the given one, entries without one fail
    static func durationCondition(_ minDuration: TimeInterval) -> SQLiteCommand {
        return SQLiteCommand(
            sql: Constants.durationCondition,
            values: [.real(minDuration)]
        )
    }

    /// Entries not earlier than the date
    static func sinceCondition(_ since: Date) -> SQLiteCommand {
        let value = SQLiteValue.real(since.timeIntervalSince1970)

        return SQLiteCommand(sql: Constants.sinceCondition, values: [value])
    }

    /// Entries earlier than the date
    static func untilCondition(_ until: Date) -> SQLiteCommand {
        let value = SQLiteValue.real(until.timeIntervalSince1970)

        return SQLiteCommand(sql: Constants.untilCondition, values: [value])
    }

    /// Condition "column IN (?, …)" sized to the values, an empty list selects nothing
    static func inList(_ column: String, _ values: [SQLiteValue]) -> String {
        let placeholders = Array(repeating: Constants.placeholder, count: values.count)
            .joined(separator: Constants.listSeparator)

        return column + Constants.inOpening + placeholders + Constants.inClosing
    }
}

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Start of the WHERE clause
        static let `where` = "WHERE "

        /// Conjunction between conditions
        static let and = " AND "

        /// Category column
        static let categoryColumn = "category"

        /// Level column
        static let levelColumn = "level"

        /// Command parameter
        static let placeholder = "?"

        /// Start of the IN list
        static let inOpening = " IN ("

        /// End of the IN list
        static let inClosing = ")"

        /// Separator between IN list items
        static let listSeparator = ", "

        /// Entries of a launch
        static let launchCondition = "launch_id = ?"

        /// Request duration at least the given one
        static let durationCondition = "duration >= ?"

        /// Inclusive lower date bound
        static let sinceCondition = "date >= ?"

        /// Exclusive upper date bound
        static let untilCondition = "date < ?"
    }
}
