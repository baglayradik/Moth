#if os(iOS)
import Foundation
import Testing
@testable import MothCore
@testable import MothUI

/// Feed model tests on in-memory storage
@MainActor
final class FeedModelTests {
    /// UserDefaults suite name, unique per test
    private let suite = "\(Fixtures.Constants.suitePrefix)\(UUID())"

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: self.suite)
    }

    /// Start loads the first page, summary, counters and launches
    @Test("Десять записей и старт → записи, сводка, счётчики и запуск загружены")
    func startLoadsFirstPageAndSummary() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        #expect(model.isLoading)

        await model.start()

        // Ten entries and a launch record
        #expect(model.items.count == 11)
        #expect(model.summary?.total == 11)
        #expect(model.shownCount == 11)
        #expect(model.totalCount == 11)
        #expect(model.launches[moth.launchID] != nil)
        #expect(model.isLoading == false)
        #expect(model.launchProblems == nil)
        model.stop()
    }

    /// Large log is not read in full, the feed has only the first page
    @Test("Тысяча записей и старт → в ленте одна страница из 100")
    func feedHoldsOnlyLoadedPages() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(1_000, into: moth)

        await model.start()

        #expect(model.items.count == 100)
        #expect(model.shownCount == 1_001)
        #expect(model.totalCount == 1_001)
        model.stop()
    }

    /// Loading more appends next pages in log order without duplicates
    @Test("Подгрузка до конца → все записи в порядке журнала, без дублей")
    func loadMoreAppendsNextPageWithoutDuplicates() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(250, into: moth)
        await model.start()

        let firstLast = try #require(model.items.last)
        await model.loadMoreIfNeeded(after: firstLast)
        #expect(model.items.count == 200)

        let secondLast = try #require(model.items.last)
        await model.loadMoreIfNeeded(after: secondLast)
        let thirdLast = try #require(model.items.last)
        await model.loadMoreIfNeeded(after: thirdLast)

        let expected = try await moth.entries().map { entry in return entry.id }
        let ids = model.items.map { entry in return entry.id }

        #expect(ids.count == 251)
        #expect(Set(ids).count == ids.count)
        #expect(ids == expected)
        model.stop()
    }

    /// Filter change resets the cursor and loads the first page for the new query
    @Test("Две страницы и фильтр уровня → одна страница только этого уровня")
    func changingFiltersRestartsFromFirstPage() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(300, into: moth, level: LogLevel.error)
        Fixtures.log(700, into: moth)
        await model.start()
        let last = try #require(model.items.last)
        await model.loadMoreIfNeeded(after: last)
        #expect(model.items.count == 200)

        model.levels = [LogLevel.error]

        let isRestarted = try await Fixtures.waitUntil {
            return model.shownCount == 300 && model.isLoading == false
        }

        #expect(isRestarted)
        #expect(model.items.count == 100)
        #expect(model.items.allSatisfy { entry in return entry.level == LogLevel.error })
        model.stop()
    }

    /// Refresh started before the new filter loads brings no old entries or counters
    @Test("Смена фильтра и обновление до её загрузки → только записи нового фильтра")
    func refreshDuringRestartKeepsOnlyNewFilter() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        // Without delay the refresh starts at once, while the new filter is still loading
        let model = FeedModel(
            store: moth,
            searchDelay: Fixtures.Constants.delay,
            refreshDelay: .zero
        )

        for index in 0..<50 {
            moth.info("\(Fixtures.Constants.messagePrefix) \(index)")
            moth.error("\(Fixtures.Constants.messagePrefix) \(index)")
        }

        await model.start()

        model.levels = [LogLevel.error]
        // Model is already loaded, so a repeated start only schedules a refresh
        await model.start()

        let isSettled = try await Fixtures.waitUntil {
            return model.isLoading == false && model.isRefreshing == false
        }

        #expect(isSettled)
        #expect(model.items.count == 50)
        #expect(model.items.allSatisfy { entry in return entry.level == LogLevel.error })
        #expect(model.shownCount == 50)
        #expect(model.summary?.total == 50)
        model.stop()
    }

    /// New entries accumulate and go on top via showPending, the loaded tail is kept
    @Test("Три страницы, пять новых записей и показ новых → новые сверху, 300 прежних на месте")
    func newEntriesWhileScrolledKeepLoadedTail() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(1_000, into: moth)
        await model.start()
        try await self.loadPages(2, into: model)

        let loaded = model.items
        #expect(loaded.count == 300)

        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)

        let isRefreshed = try await Fixtures.waitUntil {
            return model.pendingCount == 5 && model.totalCount == 1_006
        }
        model.showPending()
        let messages = model.items.prefix(5).map { entry in return entry.message }

        #expect(isRefreshed)
        #expect(messages == self.newMessages(5))
        #expect(Array(model.items.dropFirst(5)) == loaded)
        #expect(Set(model.items.map { entry in return entry.id }).count == 305)
        #expect(model.pendingCount == .zero)
        model.stop()
    }

    /// New entries are only counted, the feed does not change until the pill is tapped
    @Test("Пять новых записей → пять отложенных, лента прежняя")
    func newEntriesArePendingNotInserted() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        let loaded = model.items

        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)

        let isCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5 && model.totalCount == 16
        }

        #expect(isCounted)
        #expect(model.items == loaded)
        model.stop()
    }

    /// Pending entries do not join the feed on their own, even after later refreshes
    @Test("Пять отложенных и ещё одно обновление → лента прежняя, отложенных шесть")
    func pendingEntriesStayUntilPillIsTapped() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        let loaded = model.items

        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)
        let isFirstCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5
        }
        Fixtures.log(1, into: moth, prefix: Constants.otherText)
        let isSecondCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 6 && model.isRefreshing == false
        }

        #expect(isFirstCounted)
        #expect(isSecondCounted)
        #expect(model.items == loaded)
        model.stop()
    }

    /// Tapping the pill puts pending entries on top
    @Test("Пять отложенных и нажатие на плашку → новые сверху, отложенных нет")
    func pillShowsPendingOnTop() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)
        let isCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5 && model.isRefreshing == false
        }
        #expect(model.items.count == 11)

        model.showPending()
        let messages = model.items.prefix(5).map { entry in return entry.message }

        #expect(isCounted)
        #expect(messages == self.newMessages(5))
        #expect(model.items.count == 16)
        #expect(model.pendingCount == .zero)
        model.stop()
    }

    /// Returning to the feed after an entry card does not show pending entries by itself
    @Test("Лента скрыта и пять новых записей, возврат → отложены до нажатия на плашку")
    func returningToFeedKeepsEntriesPending() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        model.setVisible(false)
        let loaded = model.items

        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)

        let isCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5 && model.totalCount == 16
        }
        model.setVisible(true)

        #expect(isCounted)
        #expect(model.items == loaded)
        #expect(model.pendingCount == 5)
        model.stop()
    }

    /// Several batches of pending entries show on top as one block without duplicates
    @Test("Две порции отложенных и показ → восемь новых сверху по порядку, без дублей")
    func showPendingInsertsAboveWithoutDuplicates() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()

        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)
        let isFirstCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5
        }
        Fixtures.log(3, into: moth, prefix: Constants.otherText)
        let isSecondCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 8 && model.isRefreshing == false
        }

        model.showPending()
        let expected = try await moth.entries().map { entry in return entry.id }
        let ids = model.items.map { entry in return entry.id }

        #expect(isFirstCounted)
        #expect(isSecondCounted)
        #expect(ids == expected)
        #expect(Set(ids).count == 19)
        #expect(model.pendingCount == .zero)
        model.stop()
    }

    /// More than a page of new entries is read up to a known one, the loaded tail is kept
    @Test("Три страницы и 150 новых записей → все 450 по порядку, без дублей и перезапуска")
    func burstOverPageFillsGapWithoutRestart() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(1_000, into: moth)
        await model.start()
        try await self.loadPages(2, into: model)
        #expect(model.items.count == 300)
        // Without a subscription all 150 entries come in one refresh on a repeated start
        model.stop()
        Fixtures.log(150, into: moth, prefix: Constants.newPrefix)
        _ = try await moth.entries()

        await model.start()

        let isCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 150 && model.totalCount == 1_151
        }
        model.showPending()
        let isFilled = isCounted && model.items.count == 450
        let expected = try await moth.entries().prefix(450).map { entry in return entry.id }
        let ids = model.items.map { entry in return entry.id }

        #expect(isFilled)
        #expect(ids == expected)
        #expect(Set(ids).count == 450)
        model.stop()
    }

    /// No known entries at the start of the log → the feed reloads from the first page
    @Test("Журнал очищен без подписки и пять новых записей → лента только из новых")
    func headWithoutKnownEntriesRestartsFromFirstPage() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        model.stop()
        try await moth.clear()
        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)
        _ = try await moth.entries()

        await model.start()

        let isRestarted = try await Fixtures.waitUntil {
            return model.items.count == 5 && model.totalCount == 5 && model.isLoading == false
        }
        let expected = try await moth.entries().map { entry in return entry.id }

        #expect(isRestarted)
        #expect(model.items.map { entry in return entry.id } == expected)
        model.stop()
    }

    /// Clearing a category in settings leaves the hidden feed alone, its entries are gone on return
    @Test("Лента скрыта и очищена категория → прежние записи, после возврата без этой категории")
    func clearWhileHiddenRestartsOnReturn() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)

        for index in 0..<5 {
            moth.info("\(Fixtures.Constants.messagePrefix) \(index)", category: LogCategory.network)
        }

        await model.start()
        model.setVisible(false)

        try await moth.clear(matching: LogQuery(categories: [LogCategory.network]))

        let isDeferred = try await Fixtures.waitUntil {
            return model.isClearedWhileHidden
        }
        #expect(isDeferred)
        #expect(model.items.count == 16)

        model.setVisible(true)

        let isRestarted = try await Fixtures.waitUntil {
            return model.items.count == 11 && model.isLoading == false
        }
        #expect(isRestarted)
        #expect(model.items.allSatisfy { entry in return entry.category != LogCategory.network })
        model.stop()
    }

    /// Rapid search edits give the feed for the latest text
    @Test("Три правки поиска подряд → лента по последнему тексту")
    func rapidSearchEditsShowLastText() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(3, into: moth, prefix: Constants.searchText)
        Fixtures.log(4, into: moth, prefix: Constants.otherText)
        await model.start()

        model.searchText = String(Constants.searchText.prefix(1))
        model.searchText = String(Constants.searchText.prefix(2))
        model.searchText = Constants.searchText

        let isFiltered = try await Fixtures.waitUntil {
            return model.shownCount == 3 && model.isLoading == false
        }

        #expect(isFiltered)
        #expect(model.items.count == 3)
        #expect(model.items.allSatisfy { entry in
            return entry.message.hasPrefix(Constants.searchText)
        })
        model.stop()
    }

    /// Clearing the log under a level filter resets the feed, summary and both counters
    @Test("Фильтр уровня и очистка журнала → лента, сводка и счётчики пусты")
    func clearingJournalEmptiesFeedAndSummary() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth, level: LogLevel.error)
        Fixtures.log(10, into: moth)
        await model.start()
        model.levels = [LogLevel.error]
        let isFiltered = try await Fixtures.waitUntil {
            return model.shownCount == 10 && model.isLoading == false
        }
        #expect(isFiltered)

        try await model.clearJournal()

        let isCleared = try await Fixtures.waitUntil {
            return model.items.isEmpty &&
                model.summary?.total == .zero &&
                model.shownCount == .zero &&
                model.totalCount == .zero
        }

        #expect(isCleared)
        model.stop()
    }

    /// Clearing the log resets the selected time range
    @Test("Выбран диапазон и очистка журнала → диапазона нет, запрос без дат")
    func clearJournalResetsRange() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        model.range = Date(timeIntervalSince1970: Constants.rangeStart)..<Date()

        try await model.clearJournal()

        #expect(model.range == nil)
        #expect(model.query.since == nil)
        #expect(model.query.until == nil)
        model.stop()
    }

    /// Banner counts errors and slow requests only from the current launch record
    @Test("Ошибки в прошлом и текущем запуске → в баннере только ошибки и медленные текущего")
    func launchProblemsCountCurrentLaunchOnly() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = Moth.Storage.sqlite(directory: directory)
        var previous: Moth? = Fixtures.makeMoth(suite: self.suite, storage: storage)
        Fixtures.log(3, into: try #require(previous), level: LogLevel.error)
        try self.logSlowRequest(into: try #require(previous))
        _ = try await previous?.entries()
        previous = nil

        let moth = Fixtures.makeMoth(suite: self.suite, storage: storage)
        let model = self.makeModel(moth: moth)
        Fixtures.log(2, into: moth, level: LogLevel.error)
        Fixtures.log(4, into: moth)
        try self.logSlowRequest(into: moth)

        await model.start()

        #expect(model.launchProblems?.errors == 2)
        #expect(model.launchProblems?.slow == 1)
        model.stop()
    }

    /// Banner counts by the launch, not by its launch record that clearing removes
    @Test("Очистка журнала и одна ошибка → в баннере одна ошибка")
    func launchProblemsSurviveClearedLaunchEntry() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        await model.start()

        try await model.clearJournal()
        moth.error(Fixtures.Constants.messagePrefix)

        let isCounted = try await Fixtures.waitUntil {
            return model.launchProblems?.errors == 1
        }

        #expect(isCounted)
        model.stop()
    }

    /// Launch start for "Whole launch" is the launch record, after its removal the first entry
    @Test("Запись о запуске есть → её дата, удалена очисткой → дата первой записи запуска")
    func currentLaunchStartFallsBackToFirstEntry() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        await model.start()

        let launchDate = try #require(model.launches[moth.launchID]?.date)
        let fromLaunch = try await model.currentLaunchStart()
        try await model.clearJournal()
        Fixtures.log(2, into: moth)
        let dates = try await moth.entries().map { entry in return entry.date }
        let first = try #require(dates.min())
        let fromEntry = try await model.currentLaunchStart()

        #expect(fromLaunch == launchDate)
        #expect(fromEntry == first)
        model.stop()
    }

    /// Banner buttons turn on the error filter and the slow filter
    @Test("Показ ошибок и показ медленных → фильтр уровня ERROR и только медленные")
    func launchProblemsButtonsSetFilters() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(2, into: moth, level: LogLevel.error)
        Fixtures.log(3, into: moth)
        await model.start()

        model.showErrors()
        let isErrorsShown = try await Fixtures.waitUntil {
            return model.shownCount == 2 && model.isLoading == false
        }
        model.showSlow()
        let isSlowShown = try await Fixtures.waitUntil {
            return model.shownCount == .zero && model.isLoading == false
        }

        #expect(isErrorsShown)
        #expect(isSlowShown)
        #expect(model.levels == [LogLevel.error])
        #expect(model.isSlowOnly)
        model.stop()
    }

    /// Group pill counters are computed without the group's own filter, but with the others
    @Test("Выбраны ERROR и general → INFO считается без фильтра уровня, категории без своего")
    func chipCountsIgnoreOwnGroupFilter() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(3, into: moth, level: LogLevel.error)
        Fixtures.log(5, into: moth)
        moth.info(Fixtures.Constants.messagePrefix, category: LogCategory.network)
        await model.start()

        model.levels = [LogLevel.error]
        model.categories = [LogCategory.general]

        let isFiltered = try await Fixtures.waitUntil {
            return model.shownCount == 3 && model.isLoading == false
        }

        // Launch record in lifecycle and the network entry do not pass the category filter
        #expect(isFiltered)
        #expect(model.count(of: LogLevel.info) == 5)
        #expect(model.count(of: LogLevel.error) == 3)
        #expect(model.count(of: LogLevel.debug) == .zero)
        #expect(model.count(of: LogCategory.general) == 3)
        #expect(model.count(of: LogCategory.network) == .zero)
        #expect(model.summary?.total == 3)
        model.stop()
    }

    /// Strip range becomes the query since and until, the summary ignores it
    @Test("Диапазон → since и until запроса, лента пуста, сводка по всем датам")
    func rangeBecomesSinceAndUntil() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        let since = Date(timeIntervalSince1970: Constants.rangeStart)
        let until = Date(timeIntervalSince1970: Constants.rangeEnd)

        model.range = since..<until

        let isFiltered = try await Fixtures.waitUntil {
            return model.shownCount == .zero && model.isLoading == false
        }

        #expect(model.query.since == since)
        #expect(model.query.until == until)
        #expect(isFiltered)
        #expect(model.items.isEmpty)
        #expect(model.summary?.total == 11)
        model.stop()
    }

    /// Separator stands before the first entry of each series of one launch
    @Test("Серии запусков → разделитель перед каждой, без версии или запуска – только дата")
    func launchSeparatorsMarkEachLaunchRun() {
        let known = UUID()
        let unknown = UUID()
        let bare = UUID()
        let launch = LogLaunch(
            id: known,
            date: Date(timeIntervalSince1970: Constants.rangeStart),
            info: [LaunchInfo.appVersionKey: "1.2", LaunchInfo.buildKey: "34"]
        )
        let bareLaunch = LogLaunch(
            id: bare,
            date: Date(timeIntervalSince1970: Constants.rangeStart),
            info: [:]
        )
        let entries = [known, known, unknown, known, bare].map { launchID in
            return LogEntry(
                date: Date(timeIntervalSince1970: Constants.rangeEnd),
                launchID: launchID,
                level: LogLevel.info,
                category: LogCategory.general,
                message: Fixtures.Constants.messagePrefix,
                source: LogSource(file: "Feed.swift", function: "test()", line: 1)
            )
        }

        let separators = FeedModel.launchSeparators(
            in: entries,
            launches: [known: launch, bare: bareLaunch]
        )

        #expect(separators == [
            entries[0].id: FeedModel.LaunchSeparator(version: "1.2 (34)", date: launch.date),
            entries[2].id: FeedModel.LaunchSeparator(version: nil, date: entries[2].date),
            entries[3].id: FeedModel.LaunchSeparator(version: "1.2 (34)", date: launch.date),
            entries[4].id: FeedModel.LaunchSeparator(version: nil, date: bareLaunch.date),
        ])
    }
}

// MARK: - Helpers

private extension FeedModelTests {
    /// Creates a model with short search and refresh delays
    func makeModel(moth: Moth) -> FeedModel {
        return FeedModel(
            store: moth,
            searchDelay: Fixtures.Constants.delay,
            refreshDelay: Fixtures.Constants.delay
        )
    }

    /// Loads the given number of next pages
    func loadPages(_ count: Int, into model: FeedModel) async throws {
        for _ in 0..<count {
            let last = try #require(model.items.last)
            await model.loadMoreIfNeeded(after: last)
        }
    }

    /// Messages of new entries from last to first, as in the newest-first feed
    func newMessages(_ count: Int) -> [String] {
        return (0..<count).reversed().map { index in
            return "\(Constants.newPrefix) \(index)"
        }
    }

    /// Writes a successful request with duration exactly at the slow threshold
    func logSlowRequest(into moth: Moth) throws {
        let url = try #require(URL(string: Constants.requestURL))
        let response = HTTPURLResponse(
            url: url,
            statusCode: Constants.okStatus,
            httpVersion: nil,
            headerFields: nil
        )

        moth.network(
            request: URLRequest(url: url),
            response: response,
            body: nil,
            duration: moth.slowRequestThreshold
        )
    }
}

// MARK: - Constants

private extension FeedModelTests {
    enum Constants {
        /// Message prefix of entries added after loading
        static let newPrefix = "New"

        /// Search text and prefix of matching entries
        static let searchText = "xyz"

        /// Prefix of entries that match only the start of the search text
        static let otherText = "xyq"

        /// Range start, long before the entries
        static let rangeStart: TimeInterval = 100

        /// Range end, long before the entries
        static let rangeEnd: TimeInterval = 200

        /// Request URL in banner tests
        static let requestURL = "https://example.com/api"

        /// Successful response code
        static let okStatus = 200
    }
}
#endif
