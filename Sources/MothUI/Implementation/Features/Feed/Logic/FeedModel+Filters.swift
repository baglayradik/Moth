#if os(iOS)
import Foundation
import MothCore

// MARK: - Фильтры

extension FeedModel {
    /// Запрос ленты из фильтров, пустые наборы уровней и категорий – без ограничения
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

    /// Категории для плашек: известные логгеру, затем найденные в сводке и выбранные
    var categoryChoices: [LogCategory] {
        let known = self.store.categories
        let found = Set(self.categoryCounts.keys)
            .union(self.categories)
            .subtracting(known)
            .sorted { lhs, rhs in return lhs.rawValue < rhs.rawValue }

        return known + found
    }

    /// Счётчик плашки уровня, после загрузки сводки уровень без записей – ноль
    func count(of level: LogLevel) -> Int? {
        return self.summary.map { _ in return self.levelCounts[level] ?? .zero }
    }

    /// Счётчик плашки категории, после загрузки сводки категория без записей – ноль
    func count(of category: LogCategory) -> Int? {
        return self.summary.map { _ in return self.categoryCounts[category] ?? .zero }
    }

    /// Включает фильтр только ошибок, кнопка баннера
    func showErrors() {
        self.levels = [LogLevel.error]
    }

    /// Включает фильтр только медленных запросов, кнопка баннера
    func showSlow() {
        self.isSlowOnly = true
    }

    /// Начало текущего запуска: дата записи о нём, без неё – дата первой записи запуска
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

    /// Сводка текущего запуска под фильтры ленты без диапазона времени, для полосы шторки «Время»
    func launchSummary() async throws -> LogSummary {
        var query = FeedModel.summaryQuery(for: self.query)
        query.launchID = self.store.launchID

        return try await self.store.summary(matching: query)
    }

    /// Разделители запусков для загруженных записей
    var separators: [UUID: LaunchSeparator] {
        return FeedModel.launchSeparators(in: self.items, launches: self.launches)
    }

    /// Запрос сводки: те же фильтры без диапазона, чтобы полоса не сжималась до выбора
    static func summaryQuery(for query: LogQuery) -> LogQuery {
        var query = query
        query.since = nil
        query.until = nil

        return query
    }
}

// MARK: - Константы

private extension FeedModel {
    enum Constants {
        /// Сколько записей читать, чтобы узнать первую запись запуска
        static let firstEntryLimit = 1
    }
}
#endif
