#if os(iOS)
import Foundation
import MothCore

// MARK: - Filters

extension FeedModel {
    /// Feed query from the filters, empty level and category sets mean no restriction
    var query: LogQuery {
        return LogQuery(
            categories: self.categories.isEmpty ? nil : self.categories,
            levels: self.levels.isEmpty ? nil : self.levels,
            text: self.searchText,
            minDuration: self.isSlowOnly ? self.store.slowRequestThreshold : nil,
            since: self.range?.lowerBound,
            until: self.range?.upperBound,
            order: self.order
        )
    }

    /// Categories for chips: known to the logger, then found in the summary and selected
    var categoryChoices: [LogCategory] {
        let known = self.store.categories
        let found = Set(self.categoryCounts.keys)
            .union(self.categories)
            .subtracting(known)
            .sorted { lhs, rhs in return lhs.rawValue < rhs.rawValue }

        return known + found
    }

    /// Level chip counter, zero for a level without entries once the summary loads
    func count(of level: LogLevel) -> Int? {
        return self.summary.map { _ in return self.levelCounts[level] ?? .zero }
    }

    /// Category chip counter, zero for a category without entries once the summary loads
    func count(of category: LogCategory) -> Int? {
        return self.summary.map { _ in return self.categoryCounts[category] ?? .zero }
    }

    /// Enables the errors-only filter, a banner button
    func showErrors() {
        self.levels = [LogLevel.error]
    }

    /// Enables the slow-requests-only filter, a banner button
    func showSlow() {
        self.isSlowOnly = true
    }

    /// Current launch start: its launch entry date, or the launch's first entry date without one
    func currentLaunchStart() async throws -> Date? {
        if let launch = self.launches[self.store.launchID] {
            return launch.date
        }

        let page = try await self.store.page(
            matching: LogQuery(launchID: self.store.launchID, order: LogOrder.oldestFirst),
            limit: Constants.firstEntryLimit
        )

        return page.entries.first?.date
    }

    /// Current launch summary for the feed filters without a time range, for the "Time" sheet bar
    func launchSummary() async throws -> LogSummary {
        var query = FeedModel.summaryQuery(for: self.query)
        query.launchID = self.store.launchID

        return try await self.store.summary(matching: query)
    }

    /// Launch separators for loaded entries
    var separators: [UUID: LaunchSeparator] {
        return FeedModel.launchSeparators(in: self.items, launches: self.launches)
    }

    /// Summary query: same filters without the range so the bar doesn't shrink to the selection
    static func summaryQuery(for query: LogQuery) -> LogQuery {
        var query = query
        query.since = nil
        query.until = nil

        return query
    }
}

// MARK: - Constants

private extension FeedModel {
    enum Constants {
        /// How many entries to read to find the launch's first entry
        static let firstEntryLimit = 1
    }
}
#endif
