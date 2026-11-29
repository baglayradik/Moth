import Foundation

/// Сводка журнала под фильтры запроса: счётчики и гистограмма по времени
package struct LogSummary: Hashable, Sendable {
    /// Интервал сводки (bucket), полуоткрытый период [from, to)
    package struct Bucket: Hashable, Sendable {
        /// Начало периода включительно
        package let from: Date

        /// Конец периода не включительно
        package let to: Date

        /// Число записей периода
        package let total: Int

        /// Число предупреждений периода
        package let warnings: Int

        /// Число ошибок периода
        package let errors: Int

        /// Создаёт интервал из готовых значений
        package init(from: Date, to: Date, total: Int, warnings: Int, errors: Int) {
            self.from = from
            self.to = to
            self.total = total
            self.warnings = warnings
            self.errors = errors
        }
    }

    /// Число записей под фильтры
    package let total: Int

    /// Число записей по уровням, уровни без записей отсутствуют
    package let levels: [LogLevel: Int]

    /// Число записей по категориям, категории без записей отсутствуют
    package let categories: [LogCategory: Int]

    /// Число сетевых записей, чья длительность не меньше порога медленных запросов
    package let slow: Int

    /// Интервалы от старых записей к новым, пустые периоды входят, у пустого журнала их нет
    /// Интервалов не больше bucketCount и длины периода в миллисекундах, при одной дате – один
    package let buckets: [Bucket]
}

// MARK: - Раскладка по интервалам

extension LogSummary {
    /// Разбиение периода записей на равные полуоткрытые интервалы, счёт идёт в целых миллисекундах
    struct Layout {
        /// Дата самой старой записи в миллисекундах от 1970 года
        let startMs: Int64

        /// Длина периода в миллисекундах, последняя запись включена
        let spanMs: Int64

        /// Число интервалов
        let count: Int

        /// Раскладка для периода записей, при одной дате интервал один
        init(start: TimeInterval, end: TimeInterval, requestedCount: Int) {
            let startMs = Layout.milliseconds(start)
            let endMs = Layout.milliseconds(end)

            self.startMs = startMs
            self.spanMs = endMs - startMs + 1
            self.count = endMs > startMs
                ? Int(Swift.min(Int64(Swift.max(requestedCount, 1)), self.spanMs))
                : 1
        }

        /// Дата в целых миллисекундах от 1970 года, даты записей округлены до миллисекунды
        static func milliseconds(_ date: TimeInterval) -> Int64 {
            return Int64((date * Constants.millisecondsInSecond).rounded())
        }

        /// Номер интервала записи, целочисленный счёт не промахивается на границе
        func index(of date: TimeInterval) -> Int {
            let offset = Layout.milliseconds(date) - self.startMs
            let index = Int(offset * Int64(self.count) / self.spanMs)

            return Swift.min(Swift.max(index, .zero), self.count - 1)
        }

        /// Интервалы по числу записей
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

        /// Граница интервала с номером, у последнего – дата новейшей записи плюс миллисекунда
        private func edge(_ index: Int) -> Date {
            let ms = Double(self.startMs) + Double(self.spanMs * Int64(index)) / Double(self.count)

            return Date(timeIntervalSince1970: ms / Constants.millisecondsInSecond)
        }
    }
}

// MARK: - Сводка по записям в памяти

extension Array where Element == LogEntry {
    /// Сводка по записям, подходящим под фильтры запроса, за один проход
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

// MARK: - Пустая сводка

extension LogSummary {
    /// Сводка без записей
    static let empty = LogSummary(
        total: .zero,
        levels: [:],
        categories: [:],
        slow: .zero,
        buckets: []
    )
}

// MARK: - Константы

private extension LogSummary.Layout {
    enum Constants {
        /// Миллисекунд в секунде
        static let millisecondsInSecond: Double = 1000
    }
}
