import Foundation

/// Filters, order and page of a log entry query
public struct LogQuery: Hashable, Sendable {
    /// Categories to include
    public var categories: Set<LogCategory>?

    /// Levels to include
    public var levels: Set<LogLevel>?

    /// Whether to include only warnings and errors
    public var problemsOnly: Bool

    /// Text to find in the message, metadata or payload, ignoring case
    public var text: String?

    /// App launch to include entries from
    public var launchID: UUID?

    /// Minimum network request duration in seconds, inclusive
    public var minDuration: TimeInterval?

    /// Earliest entry date, inclusive
    public var since: Date?

    /// Latest entry date, exclusive
    public var until: Date?

    /// Order of the returned entries
    public var order: LogOrder

    /// Maximum number of entries to return
    public var limit: Int?

    /// Number of entries to skip from the start
    public var offset: Int

    /// Creates a query, by default for all entries, newest first
    public init(
        categories: Set<LogCategory>? = nil,
        levels: Set<LogLevel>? = nil,
        problemsOnly: Bool = false,
        text: String? = nil,
        launchID: UUID? = nil,
        minDuration: TimeInterval? = nil,
        since: Date? = nil,
        until: Date? = nil,
        order: LogOrder = .newestFirst,
        limit: Int? = nil,
        offset: Int = 0
    ) {
        self.categories = categories
        self.levels = levels
        self.problemsOnly = problemsOnly
        self.text = text
        self.launchID = launchID
        self.minDuration = minDuration
        self.since = since
        self.until = until
        self.order = order
        self.limit = limit
        self.offset = offset
    }

    /// Текст поиска без пробелов по краям и в нижнем регистре, или nil, если он пуст
    var normalizedText: String? {
        guard
            let text = self.text?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            text.isEmpty == false
        else {
            return nil
        }

        return text
    }

    /// Проверяет фильтры запроса без учёта порядка и страницы
    func matches(_ entry: LogEntry) -> Bool {
        // Поиск по тексту самый дорогой, поэтому идёт последним
        return self.matchesCategory(of: entry) &&
            self.matchesLevel(of: entry) &&
            self.matchesLaunch(of: entry) &&
            self.matchesDuration(of: entry) &&
            self.matchesDate(of: entry) &&
            self.matchesText(of: entry)
    }

    /// Текст записи в нижнем регистре, по которому идёт поиск
    static func searchText(of entry: LogEntry) -> String {
        let metadataTexts = entry.metadata.flatMap { key, value in return [key, value] }
        let payloadTexts = entry.payload?.value.stringLeaves ?? []

        return ([entry.message] + metadataTexts + payloadTexts)
            .joined(separator: Constants.searchTextSeparator)
            .lowercased()
    }
}

// MARK: - Фильтры

private extension LogQuery {
    /// Проверяет категорию записи
    func matchesCategory(of entry: LogEntry) -> Bool {
        guard let categories = self.categories else {
            return true
        }

        return categories.contains(entry.category)
    }

    /// Проверяет уровень записи и признак проблемы
    func matchesLevel(of entry: LogEntry) -> Bool {
        let matchesLevels = self.levels?.contains(entry.level) ?? true
        let matchesProblems = self.problemsOnly == false || entry.isProblem

        return matchesLevels && matchesProblems
    }

    /// Проверяет запуск приложения
    func matchesLaunch(of entry: LogEntry) -> Bool {
        guard let launchID = self.launchID else {
            return true
        }

        return entry.launchID == launchID
    }

    /// Проверяет, что у записи есть длительность сетевого запроса не меньше минимальной
    func matchesDuration(of entry: LogEntry) -> Bool {
        guard let minDuration = self.minDuration else {
            return true
        }

        guard let duration = entry.network?.duration else {
            return false
        }

        return duration >= minDuration
    }

    /// Проверяет, что дата записи внутри полуинтервала since..<until
    func matchesDate(of entry: LogEntry) -> Bool {
        let isAfterSince = self.since.map { since in return entry.date >= since } ?? true
        let isBeforeUntil = self.until.map { until in return entry.date < until } ?? true

        return isAfterSince && isBeforeUntil
    }

    /// Ищет текст запроса в тексте записи
    func matchesText(of entry: LogEntry) -> Bool {
        guard let text = self.normalizedText else {
            return true
        }

        return LogQuery.searchText(of: entry).contains(text)
    }
}

// MARK: - Выборка из массива

extension Array where Element == LogEntry {
    /// Фильтрует, упорядочивает и делит записи на страницы, при равных датах порядок вставки
    func applying(_ query: LogQuery) -> [LogEntry] {
        let sorted = self.enumerated()
            .filter { pair in return query.matches(pair.element) }
            .sorted { lhs, rhs in
                return (lhs.element.date, lhs.offset) < (rhs.element.date, rhs.offset)
            }
            .map { pair in return pair.element }

        let ordered: [LogEntry]

        switch query.order {
        case .oldestFirst:
            ordered = sorted

        case .newestFirst:
            ordered = sorted.reversed()
        }

        let page = ordered.dropFirst(Swift.max(query.offset, .zero))

        guard let limit = query.limit else {
            return Array(page)
        }

        return Array(page.prefix(Swift.max(limit, .zero)))
    }
}

// MARK: - Константы

private extension LogQuery {
    enum Constants {
        /// Разделитель частей текста, по которому идёт поиск
        static let searchTextSeparator = "\n"
    }
}
