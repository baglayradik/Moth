import Foundation

/// Фильтр, порядок и страница выборки записей лога
public struct LogQuery: Hashable, Sendable {
    /// Категории, записи которых попадут в выборку, nil – все категории
    public var categories: Set<LogCategory>?

    /// Уровни, записи которых попадут в выборку, nil – все уровни
    public var levels: Set<LogLevel>?

    /// Только предупреждения и ошибки
    public var problemsOnly: Bool

    /// Текст для поиска без учёта регистра по сообщению, метаданным и полезной нагрузке
    public var text: String?

    /// Запуск приложения, записи которого попадут в выборку, nil – все запуски
    public var launchID: UUID?

    /// Наименьшая длительность сетевого запроса в секундах включительно, записи без неё не проходят
    public var minDuration: TimeInterval?

    /// Нижняя граница даты включительно
    public var since: Date?

    /// Верхняя граница даты не включительно
    public var until: Date?

    /// Порядок записей в выборке
    public var order: LogOrder

    /// Наибольшее число записей в выборке, nil – без ограничения
    public var limit: Int?

    /// Сколько записей пропустить с начала выборки
    public var offset: Int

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
