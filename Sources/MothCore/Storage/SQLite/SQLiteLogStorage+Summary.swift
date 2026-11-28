import Foundation

// MARK: - Сводка

extension SQLiteLogStorage {
    /// Сводка запросами GROUP BY без разбора JSON, при недоступной базе – по буферу
    func summary(
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) throws -> LogSummary {
        do {
            return try self.withDatabase(retryingOpenAfter: nil) { connection in
                return try SQLiteLogStorage.summary(
                    in: connection,
                    matching: query,
                    bucketCount: bucketCount,
                    slowThreshold: slowThreshold
                )
            }
        } catch is SQLiteLogStorage.UnavailableError {
            return self.pending.summary(
                matching: query,
                bucketCount: bucketCount,
                slowThreshold: slowThreshold
            )
        }
    }
}

// MARK: - Запросы

private extension SQLiteLogStorage {
    /// Читает границы периода, затем счётчики по уровням, категориям, медленным и интервалам
    static func summary(
        in connection: SQLiteConnection,
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) throws -> LogSummary {
        let filter = SQLiteLogStorage.filter(for: query)
        let bounds = try connection.query(
            SQLiteLogStorage.sql(Constants.selectBounds, filter),
            filter.values
        ) { row in
            return (total: Int(row.integer(0)), start: row.real(1), end: row.real(2))
        }

        guard let bound = bounds.first, bound.total > .zero else {
            return LogSummary.empty
        }

        let layout = LogSummary.Layout(
            start: bound.start,
            end: bound.end,
            requestedCount: bucketCount
        )
        let levels = try connection.query(
            SQLiteLogStorage.sql(Constants.selectLevels, filter, Constants.groupByFirst),
            filter.values
        ) { row in
            return (ordinal: Int(row.integer(0)), count: Int(row.integer(1)))
        }
        let categories = try connection.query(
            SQLiteLogStorage.sql(Constants.selectCategories, filter, Constants.groupByFirst),
            filter.values
        ) { row in
            return (category: LogCategory(rawValue: row.text(0)), count: Int(row.integer(1)))
        }
        // Медленные – те же записи, что даёт фильтр длительности, не меньше порога
        var slowQuery = query
        slowQuery.minDuration = Swift.max(query.minDuration ?? slowThreshold, slowThreshold)
        let slowFilter = SQLiteLogStorage.filter(for: slowQuery)
        let slow = try connection.query(
            SQLiteLogStorage.sql(Constants.selectCount, slowFilter),
            slowFilter.values
        ) { row in
            return Int(row.integer(.zero))
        }
        let rows = try connection.query(
            SQLiteLogStorage.sql(Constants.selectBuckets, filter, Constants.groupByFirst),
            SQLiteLogStorage.bucketValues(layout) + filter.values
        ) { row in
            return (
                index: Int(row.integer(0)),
                total: Int(row.integer(1)),
                warnings: Int(row.integer(2)),
                errors: Int(row.integer(3))
            )
        }

        var totals = Array<Int>(repeating: .zero, count: layout.count)
        var warnings = totals
        var errors = totals

        for row in rows {
            // Запись, вставленная между запросами, может выйти за период, индекс не доверяем базе
            let index = Swift.min(Swift.max(row.index, .zero), layout.count - 1)

            totals[index] += row.total
            warnings[index] += row.warnings
            errors[index] += row.errors
        }

        return LogSummary(
            total: bound.total,
            levels: Dictionary(
                uniqueKeysWithValues: LogLevel.allCases.compactMap { level in
                    let count = levels.first { row in return row.ordinal == level.ordinal }?.count

                    return count.map { count in return (level, count) }
                }
            ),
            categories: Dictionary(
                uniqueKeysWithValues: categories.map { category in
                    return (category.category, category.count)
                }
            ),
            slow: slow.first ?? .zero,
            buckets: layout.buckets(totals: totals, warnings: warnings, errors: errors)
        )
    }

    /// Параметры выражения номера интервала и подсчёта предупреждений и ошибок
    static func bucketValues(_ layout: LogSummary.Layout) -> [SQLiteValue] {
        return [
            .integer(layout.startMs),
            .integer(Int64(layout.count)),
            .integer(layout.spanMs),
            .integer(Int64(layout.count - 1)),
            .integer(Int64(LogLevel.warning.ordinal)),
            .integer(Int64(LogLevel.error.ordinal)),
        ]
    }

    /// Команда из начала выборки, условия фильтра и необязательного хвоста
    static func sql(_ select: String, _ filter: SQLiteCommand, _ tail: String? = nil) -> String {
        return [select, filter.sql, tail ?? String()]
            .filter { part in return part.isEmpty == false }
            .joined(separator: Constants.separator)
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Число записей и границы дат
        static let selectBounds = "SELECT COUNT(*), MIN(date), MAX(date) FROM entries"

        /// Число записей по уровням
        static let selectLevels = "SELECT level, COUNT(*) FROM entries"

        /// Число записей по категориям
        static let selectCategories = "SELECT category, COUNT(*) FROM entries"

        /// Число записей
        static let selectCount = "SELECT COUNT(*) FROM entries"

        /// Число записей, предупреждений и ошибок по номеру интервала, не дальше последнего
        static let selectBuckets = """
            SELECT MIN((CAST(ROUND(date * 1000) AS INTEGER) - ?) * ? / ?, ?), COUNT(*), \
            COALESCE(SUM(level = ?), 0), COALESCE(SUM(level = ?), 0) FROM entries
            """

        /// Группировка по первому столбцу выборки
        static let groupByFirst = "GROUP BY 1"

        /// Разделитель частей команды
        static let separator = " "
    }
}
