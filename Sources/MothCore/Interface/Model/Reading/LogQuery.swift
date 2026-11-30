import Foundation

/// Filters, order and page of a log entry query
public struct LogQuery: Hashable, Sendable {
    /// Categories to include
    public var categories: Set<LogCategory>?

    /// Levels to include
    public var levels: Set<LogLevel>?

    /// Text to find in the message or payload, ignoring case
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
        self.text = text
        self.launchID = launchID
        self.minDuration = minDuration
        self.since = since
        self.until = until
        self.order = order
        self.limit = limit
        self.offset = offset
    }

    /// Search text trimmed and lowercased, or nil when it is empty
    var normalizedText: String? {
        guard
            let text = self.text?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            text.isEmpty == false
        else {
            return nil
        }

        return text
    }

    /// Checks the entry against the query filters, ignoring order and page
    func matches(_ entry: LogEntry) -> Bool {
        guard self.categories?.contains(entry.category) ?? true else { return false }
        guard self.levels?.contains(entry.level) ?? true else { return false }
        guard self.launchID == nil || self.launchID == entry.launchID else { return false }

        if let minDuration = self.minDuration {
            guard let duration = entry.network?.duration else { return false }
            guard duration >= minDuration else { return false }
        }

        guard self.since.map({ since in return entry.date >= since }) ?? true else { return false }
        guard self.until.map({ until in return entry.date < until }) ?? true else { return false }

        // Text search is the most expensive check, so it runs last
        guard let text = self.normalizedText else { return true }

        return LogQuery.searchText(of: entry).contains(text)
    }

    /// Lowercased entry text that the search runs against
    static func searchText(of entry: LogEntry) -> String {
        let payloadTexts = entry.payload?.value.stringLeaves ?? []

        return ([entry.message] + payloadTexts)
            .joined(separator: Constants.searchTextSeparator)
            .lowercased()
    }
}

// MARK: - Array query

extension Array where Element == LogEntry {
    /// Filters, orders and pages entries, keeping insertion order for equal dates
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

// MARK: - Constants

private extension LogQuery {
    enum Constants {
        /// Separator between parts of the search text
        static let searchTextSeparator = "\n"
    }
}
