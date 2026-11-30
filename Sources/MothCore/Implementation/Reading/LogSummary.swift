import Foundation

/// Journal summary for the query filters with counters and a histogram over time
package struct LogSummary: Hashable, Sendable {
    /// Summary bucket, a half-open period [from, to)
    package struct Bucket: Hashable, Sendable {
        /// Period start, inclusive
        package let from: Date

        /// Period end, exclusive
        package let to: Date

        /// Number of entries in the period
        package let total: Int

        /// Number of warnings in the period
        package let warnings: Int

        /// Number of errors in the period
        package let errors: Int

        /// Creates a bucket from ready values
        package init(from: Date, to: Date, total: Int, warnings: Int, errors: Int) {
            self.from = from
            self.to = to
            self.total = total
            self.warnings = warnings
            self.errors = errors
        }
    }

    /// Number of entries matching the filters
    package let total: Int

    /// Number of entries per level, levels without entries are absent
    package let levels: [LogLevel: Int]

    /// Number of entries per category, categories without entries are absent
    package let categories: [LogCategory: Int]

    /// Number of network entries whose duration is at least the slow request threshold
    package let slow: Int

    /// Buckets from oldest to newest entries including empty periods, at most bucketCount of them
    package let buckets: [Bucket]
}

// MARK: - Bucket layout

extension LogSummary {
    /// Split of the entry period into equal half-open buckets counted in whole milliseconds
    struct Layout {
        /// Date of the oldest entry in milliseconds since 1970
        let startMs: Int64

        /// Period length in milliseconds, the last entry included
        let spanMs: Int64

        /// Number of buckets
        let count: Int

        /// Layout for the entry period, a single date gets one bucket
        init(start: TimeInterval, end: TimeInterval, requestedCount: Int) {
            let startMs = Layout.milliseconds(start)
            let endMs = Layout.milliseconds(end)

            self.startMs = startMs
            self.spanMs = endMs - startMs + 1
            self.count = endMs > startMs
                ? Int(Swift.min(Int64(Swift.max(requestedCount, 1)), self.spanMs))
                : 1
        }

        /// Date in whole milliseconds since 1970, entry dates are rounded to a millisecond
        static func milliseconds(_ date: TimeInterval) -> Int64 {
            return Int64((date * Constants.millisecondsInSecond).rounded())
        }

        /// Bucket index of an entry, integer math does not miss at the boundary
        func index(of date: TimeInterval) -> Int {
            let offset = Layout.milliseconds(date) - self.startMs
            let index = Int(offset * Int64(self.count) / self.spanMs)

            return Swift.min(Swift.max(index, .zero), self.count - 1)
        }

        /// Buckets for the entry counts
        func buckets(totals: [Int], warnings: [Int], errors: [Int]) -> [Bucket] {
            return (0..<self.count).map { index in
                return Bucket(
                    from: self.edge(index),
                    to: self.edge(index + 1),
                    total: totals[index],
                    warnings: warnings[index],
                    errors: errors[index]
                )
            }
        }

        /// Bucket edge at the index, the last one is the newest entry date plus a millisecond
        private func edge(_ index: Int) -> Date {
            let ms = Double(self.startMs) + Double(self.spanMs * Int64(index)) / Double(self.count)

            return Date(timeIntervalSince1970: ms / Constants.millisecondsInSecond)
        }
    }
}

// MARK: - In-memory summary

extension Array where Element == LogEntry {
    /// Summary of the entries matching the query filters in one pass
    func summary(
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) -> LogSummary {
        let matching = self.filter { entry in return query.matches(entry) }

        guard
            let start = matching.map({ entry in return entry.date.timeIntervalSince1970 }).min(),
            let end = matching.map({ entry in return entry.date.timeIntervalSince1970 }).max()
        else {
            return LogSummary.empty
        }

        let layout = LogSummary.Layout(start: start, end: end, requestedCount: bucketCount)
        var totals = Array<Int>(repeating: .zero, count: layout.count)
        var warnings = totals
        var errors = totals
        var levels: [LogLevel: Int] = [:]
        var categories: [LogCategory: Int] = [:]
        var slow = Int.zero

        for entry in matching {
            let index = layout.index(of: entry.date.timeIntervalSince1970)

            totals[index] += 1
            levels[entry.level, default: .zero] += 1
            categories[entry.category, default: .zero] += 1

            switch entry.level {
            case .warning:
                warnings[index] += 1

            case .error:
                errors[index] += 1

            case .debug, .info:
                break
            }

            if let duration = entry.network?.duration, duration >= slowThreshold {
                slow += 1
            }
        }

        return LogSummary(
            total: matching.count,
            levels: levels,
            categories: categories,
            slow: slow,
            buckets: layout.buckets(totals: totals, warnings: warnings, errors: errors)
        )
    }
}

// MARK: - Empty summary

extension LogSummary {
    /// Summary without entries
    static let empty = LogSummary(
        total: .zero,
        levels: [:],
        categories: [:],
        slow: .zero,
        buckets: []
    )
}

// MARK: - Constants

private extension LogSummary.Layout {
    enum Constants {
        /// Milliseconds in a second
        static let millisecondsInSecond: Double = 1000
    }
}
