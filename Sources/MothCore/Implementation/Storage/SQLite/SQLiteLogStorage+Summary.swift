import Foundation

// MARK: - Summary

extension SQLiteLogStorage {
    /// Summary through GROUP BY queries without JSON decoding, from the buffer if unavailable
    func summary(
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) throws -> LogSummary {
        return try self.withDatabaseOrBuffer { connection in
            return try SQLiteLogStorage.summary(
                in: connection,
                matching: query,
                bucketCount: bucketCount,
                slowThreshold: slowThreshold
            )
        } buffer: {
            return self.pending.map { stored in return stored.entry }.summary(
                matching: query,
                bucketCount: bucketCount,
                slowThreshold: slowThreshold
            )
        }
    }
}

// MARK: - Queries

private extension SQLiteLogStorage {
    /// Reads the period bounds, then counts by level, category, slow entries and bucket
    static func summary(
        in connection: SQLiteConnection,
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) throws -> LogSummary {
        let filter = SQLiteLogStorage.filter(for: query)
        let bounds = try connection.query(
            SQLiteLogStorage.sql(Constants.selectBounds, filter.sql),
            filter.values
        ) { row in
            return (
                total: Int(row.integer(Constants.boundsTotalColumn)),
                start: row.real(Constants.boundsStartColumn),
                end: row.real(Constants.boundsEndColumn)
            )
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
            SQLiteLogStorage.sql(Constants.selectLevels, filter.sql, Constants.groupByFirst),
            filter.values
        ) { row in
            return (
                ordinal: Int(row.integer(Constants.groupKeyColumn)),
                count: Int(row.integer(Constants.groupCountColumn))
            )
        }
        let categories = try connection.query(
            SQLiteLogStorage.sql(
                Constants.selectCategories,
                filter.sql,
                Constants.groupByFirst
            ),
            filter.values
        ) { row in
            return (
                category: LogCategory(rawValue: row.text(Constants.groupKeyColumn)),
                count: Int(row.integer(Constants.groupCountColumn))
            )
        }
        // Slow entries are the ones the duration filter returns, at least the threshold
        var slowQuery = query
        slowQuery.minDuration = Swift.max(query.minDuration ?? slowThreshold, slowThreshold)
        let slow = try SQLiteLogStorage.count(matching: slowQuery, in: connection)
        let rows = try connection.query(
            SQLiteLogStorage.sql(Constants.selectBuckets, filter.sql, Constants.groupByFirst),
            SQLiteLogStorage.bucketValues(layout) + filter.values
        ) { row in
            return (
                index: Int(row.integer(Constants.groupKeyColumn)),
                total: Int(row.integer(Constants.groupCountColumn)),
                warnings: Int(row.integer(Constants.bucketWarningsColumn)),
                errors: Int(row.integer(Constants.bucketErrorsColumn))
            )
        }

        var totals = Array<Int>(repeating: .zero, count: layout.count)
        var warnings = totals
        var errors = totals

        for row in rows {
            // An entry inserted between queries can fall outside the period so the index is clamped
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
            slow: slow,
            buckets: layout.buckets(totals: totals, warnings: warnings, errors: errors)
        )
    }

    /// Parameters of the bucket index expression and warning and error counts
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
}

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Entry count and date bounds
        static let selectBounds = "SELECT COUNT(*), MIN(date), MAX(date) FROM entries"

        /// Entry count by level
        static let selectLevels = "SELECT level, COUNT(*) FROM entries"

        /// Entry count by category
        static let selectCategories = "SELECT category, COUNT(*) FROM entries"

        /// Entry, warning and error counts by bucket index, capped at the last bucket
        static let selectBuckets = """
            SELECT MIN((CAST(ROUND(date * 1000) AS INTEGER) - ?) * ? / ?, ?), COUNT(*), \
            COALESCE(SUM(level = ?), 0), COALESCE(SUM(level = ?), 0) FROM entries
            """

        /// Groups by the first selected column
        static let groupByFirst = "GROUP BY 1"

        /// Entry count column in the bounds select
        static let boundsTotalColumn: Int32 = 0

        /// Earliest date column in the bounds select
        static let boundsStartColumn: Int32 = 1

        /// Latest date column in the bounds select
        static let boundsEndColumn: Int32 = 2

        /// Group key column in a grouped select
        static let groupKeyColumn: Int32 = 0

        /// Entry count column in a grouped select
        static let groupCountColumn: Int32 = 1

        /// Warning count column in the buckets select
        static let bucketWarningsColumn: Int32 = 2

        /// Error count column in the buckets select
        static let bucketErrorsColumn: Int32 = 3
    }
}
