#if os(iOS)
import Foundation
import MothCore

/// Feed model
@MainActor
final class FeedModel: ObservableObject {
    /// Loaded entries in feed order, read pages only
    @Published private(set) var items: [LogEntry] = []

    /// Summary for the filters without a range, nil until loaded
    @Published private(set) var summary: LogSummary?

    /// Level chip counters: summary without the level filter
    @Published private(set) var levelCounts: [LogLevel: Int] = [:]

    /// Category chip counters: summary without the category filter
    @Published private(set) var categoryCounts: [LogCategory: Int] = [:]

    /// Number of entries matching all filters, X in "Showing X of Y"
    @Published private(set) var shownCount = Int.zero

    /// Number of entries in the whole log, Y in "Showing X of Y"
    @Published private(set) var totalCount = Int.zero

    /// App launches by ID
    @Published private(set) var launches: [UUID: LogLaunch] = [:]

    /// Current launch errors and slow requests without filters, nil if there are none
    @Published private(set) var launchProblems: (errors: Int, slow: Int)?

    /// Number of new entries held back while the feed isn't at the top
    @Published private(set) var pendingCount = Int.zero

    /// Whether a page is loading, true before the first load too so the empty state doesn't flash
    @Published private(set) var isLoading = true

    /// Last error text, nil if there is no error
    @Published var errorText: String?

    /// Selected levels, an empty set means all levels
    @Published var levels: Set<LogLevel> = [] {
        didSet { self.restart() }
    }

    /// Selected categories, an empty set means all categories
    @Published var categories: Set<LogCategory> = [] {
        didSet { self.restart() }
    }

    /// Slow network requests only
    @Published var isSlowOnly = false {
        didSet { self.restart() }
    }

    /// Search text, the feed reloads after a delay
    @Published var searchText = String() {
        didSet { self.scheduleSearch() }
    }

    /// Date range selected on the activity bar
    @Published var range: Range<Date>? {
        didSet { self.restart() }
    }

    /// Feed order
    @Published var order = LogOrder.newestFirst {
        didSet { self.restart() }
    }

    /// Entry time zone selected in settings
    @Published private(set) var timeZone: TimeZone

    /// Logger the log is read from
    let store: any LogStore

    /// Search delay after a text edit in seconds
    private let searchDelay: TimeInterval

    /// Refresh delay after a log change in seconds
    private let refreshDelay: TimeInterval

    /// Query used to load the entries and cursors
    private var loadedQuery = LogQuery()

    /// Cursor after which the last loaded page was requested
    private var lastPageCursor: LogCursor?

    /// Next page cursor, nil once the feed is fully loaded
    private var nextCursor: LogCursor?

    /// Load generation, bumped on every restart so responses from older generations are dropped
    private var generation = Int.zero

    /// First page load
    private var loadTask: Task<Void, Never>?

    /// Debounced search
    private var searchTask: Task<Void, Never>?

    /// Debounced refresh on log changes
    private var refreshTask: Task<Void, Never>?

    /// Log change subscription
    private var changesTask: Task<Void, Never>?

    /// Whether log changes arrived while a refresh was already reading data
    private var isRefreshPending = false

    /// New entries above the feed in its order, waiting for a pill tap
    private var pending: [LogEntry] = [] {
        didSet { self.pendingCount = self.pending.count }
    }

    /// Whether the feed is visible rather than an entry card or settings on top of it
    private var isVisible = true

    /// Whether the log was cleared while the feed was hidden, it reloads on return
    private(set) var isClearedWhileHidden = false

    /// Creates the feed model with search and refresh delays
    init(
        store: any LogStore,
        searchDelay: TimeInterval = 0.25,
        refreshDelay: TimeInterval = 0.3
    ) {
        self.store = store
        self.timeZone = store.timeZone
        self.searchDelay = searchDelay
        self.refreshDelay = refreshDelay
    }

    /// Saves the time zone in the logger and applies it to timestamps on all screens
    func setTimeZone(_ timeZone: TimeZone) {
        self.store.setTimeZone(timeZone)
        self.timeZone = timeZone
    }

    /// Subscribes to changes and loads the feed, refreshes the top when shown again
    func start() async {
        self.subscribeToChanges()

        guard self.summary == nil else {
            self.scheduleRefresh()
            return
        }

        await self.refresh()
    }

    /// Unsubscribes from changes and cancels the pending refresh
    func stop() {
        self.changesTask?.cancel()
        self.changesTask = nil
        self.refreshTask?.cancel()
        self.refreshTask = nil
        self.isRefreshPending = false
    }

    /// Whether a refresh on log changes is in progress, including the delay before it
    var isRefreshing: Bool {
        return self.refreshTask != nil
    }

    /// Loads the next page if the entry is among the last loaded ones
    func loadMoreIfNeeded(after entry: LogEntry) async {
        let isNearEnd = self.items.suffix(Constants.prefetchDistance).contains { item in
            return item.id == entry.id
        }

        guard isNearEnd, let cursor = self.nextCursor else {
            return
        }

        await self.loadPage(after: cursor)
    }

    /// Reloads the feed from the first page and the counters
    func refresh() async {
        self.restart()
        await self.loadTask?.value
    }

    /// Deletes the whole log, resets the range and reloads the feed
    func clearJournal() async throws {
        try await self.store.clear(matching: LogQuery())
        // Assigning the range restarts the feed even if the value is unchanged
        self.range = nil
        await self.loadTask?.value
    }

    /// Inserts pending new entries at the top of the feed without duplicates
    func showPending() {
        let known = Set(self.items.map { item in return item.id })

        self.items = self.pending.filter { entry in
            return known.contains(entry.id) == false
        } + self.items
        self.pending = []
    }

    /// Remembers whether the feed is visible and reloads it on return if the log was cleared
    func setVisible(_ visible: Bool) {
        self.isVisible = visible

        guard visible, self.isClearedWhileHidden else {
            return
        }

        self.restart()
    }
}

// MARK: - Loading

private extension FeedModel {
    /// Cancels the current load and loads the first page for the current filters
    func restart() {
        self.generation += 1
        self.loadTask?.cancel()
        self.searchTask?.cancel()
        self.refreshTask?.cancel()
        self.refreshTask = nil
        self.isRefreshPending = false
        self.isClearedWhileHidden = false
        self.pending = []
        self.isLoading = true

        let generation = self.generation
        let query = self.query

        self.loadTask = Task { [weak self] in
            await self?.loadFirstPage(query: query, generation: generation)
        }
    }

    /// Loads the first page and counters, applying them only if the generation hasn't changed
    func loadFirstPage(query: LogQuery, generation: Int) async {
        do {
            let page = try await self.store.page(matching: query, limit: Constants.pageSize)
            let stats = try await self.fetchStats(for: query)

            guard generation == self.generation else {
                return
            }

            self.loadedQuery = query
            self.items = page.entries
            self.lastPageCursor = nil
            self.nextCursor = page.next
            self.apply(stats)
            self.errorText = nil
        } catch {
            guard generation == self.generation else {
                return
            }

            self.errorText = error.localizedDescription
        }

        self.isLoading = false
    }

    /// Appends the page after the cursor to the feed end without duplicates, one load at a time
    func loadPage(after cursor: LogCursor?) async {
        guard self.isLoading == false else {
            return
        }

        let generation = self.generation
        self.isLoading = true

        do {
            let page = try await self.store.page(
                matching: self.loadedQuery,
                after: cursor,
                limit: Constants.pageSize
            )

            guard generation == self.generation else {
                return
            }

            let known = Set(self.items.map { item in return item.id })

            self.items += page.entries.filter { entry in return known.contains(entry.id) == false }
            self.lastPageCursor = cursor
            self.nextCursor = page.next
        } catch {
            guard generation == self.generation else {
                return
            }

            self.errorText = error.localizedDescription
        }

        self.isLoading = false
    }

    /// Reads the summary without a range, chip counters, both counts and launches
    func fetchStats(for query: LogQuery) async throws -> Stats {
        let store = self.store
        let summaryQuery = FeedModel.summaryQuery(for: query)
        var withoutLevels = summaryQuery
        withoutLevels.levels = nil
        var withoutCategories = summaryQuery
        withoutCategories.categories = nil

        async let summary = store.summary(matching: summaryQuery)
        // Without an active filter its counters match the main summary, so no extra request
        async let levelSummary = FeedModel.chipSummary(
            store: store,
            query: withoutLevels,
            isNeeded: summaryQuery.levels != nil
        )
        async let categorySummary = FeedModel.chipSummary(
            store: store,
            query: withoutCategories,
            isNeeded: summaryQuery.categories != nil
        )
        async let shownCount = store.count(matching: query)
        async let totalCount = store.count(matching: LogQuery())
        async let launches = store.launches()
        // By launch ID since its launch entry is removed by clearing and evicted first
        async let launchSummary = store.summary(
            matching: LogQuery(launchID: store.launchID),
            bucketCount: Constants.chipBucketCount
        )

        let mainSummary = try await summary

        return try await Stats(
            summary: mainSummary,
            levelCounts: (levelSummary ?? mainSummary).levels,
            categoryCounts: (categorySummary ?? mainSummary).categories,
            shownCount: shownCount,
            totalCount: totalCount,
            launches: Dictionary(
                launches.map { launch in return (launch.id, launch) },
                uniquingKeysWith: { first, _ in return first }
            ),
            launchProblems: FeedModel.problems(in: launchSummary)
        )
    }

    /// Publishes the summary, counters and launches
    func apply(_ stats: Stats) {
        self.summary = stats.summary
        self.levelCounts = stats.levelCounts
        self.categoryCounts = stats.categoryCounts
        self.shownCount = stats.shownCount
        self.totalCount = stats.totalCount
        self.launches = stats.launches
        self.launchProblems = stats.launchProblems
    }
}

// MARK: - Live updates

private extension FeedModel {
    /// Resubscribes to log changes
    func subscribeToChanges() {
        self.changesTask?.cancel()

        let changes = self.store.changes

        self.changesTask = Task { [weak self] in
            for await change in changes {
                guard let self = self else {
                    return
                }

                self.handle(change)
            }
        }
    }

    /// Clearing restarts the visible feed or waits for its return, a new entry schedules a refresh
    func handle(_ change: LogChange) {
        switch change {
        case .appended:
            self.scheduleRefresh()

        case .cleared:
            guard self.isVisible else {
                self.isClearedWhileHidden = true
                return
            }

            self.restart()
        }
    }

    /// Schedules a refresh after a delay, one at a time, events during a read trigger another
    func scheduleRefresh() {
        guard self.refreshTask == nil else {
            self.isRefreshPending = true
            return
        }

        let delay = FeedModel.nanoseconds(self.refreshDelay)

        self.refreshTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: delay)
            } catch {
                return
            }

            // Events during the delay are included in this read
            self?.isRefreshPending = false
            await self?.refreshLoaded()

            guard Task.isCancelled == false, let self = self else {
                return
            }

            self.refreshTask = nil

            if self.isRefreshPending {
                self.isRefreshPending = false
                self.scheduleRefresh()
            }
        }
    }

    /// Refreshes counters and new entries: top for newest first, bottom for a fully loaded feed
    func refreshLoaded() async {
        let generation = self.generation
        let query = self.loadedQuery

        do {
            switch query.order {
            case .newestFirst where self.items.isEmpty && self.pending.isEmpty:
                let page = try await self.store.page(matching: query, limit: Constants.pageSize)
                let stats = try await self.fetchStats(for: query)

                guard self.isCurrent(generation: generation, query: query) else {
                    return
                }

                // An empty feed has nothing to shift, the first page goes in at once
                self.apply(stats)
                self.items = page.entries
                self.nextCursor = page.next

            case .newestFirst:
                let fresh = try await self.fetchFreshHead(query: query, generation: generation)

                guard self.isCurrent(generation: generation, query: query) else {
                    return
                }

                let stats = try await self.fetchStats(for: query)

                guard self.isCurrent(generation: generation, query: query) else {
                    return
                }

                self.apply(stats)

                guard let fresh = fresh else {
                    self.restart()
                    return
                }

                self.addPending(fresh)

            case .oldestFirst:
                let stats = try await self.fetchStats(for: query)

                guard self.isCurrent(generation: generation, query: query) else {
                    return
                }

                self.apply(stats)

                // shortcut: the tail waits for an event while paging, append at once if it shows
                if self.nextCursor == nil {
                    await self.loadPage(after: self.lastPageCursor)
                }
            }
        } catch {
            guard self.isCurrent(generation: generation, query: query) else {
                return
            }

            self.errorText = error.localizedDescription
        }
    }

    /// Response is current: same generation and the query matches what the filters need now
    func isCurrent(generation: Int, query: LogQuery) -> Bool {
        // Also drops a refresh started before the restart's first page arrived
        return generation == self.generation && query == self.query
    }

    /// New top entries up to the first known one, nil if known ones are gone or there are too many
    func fetchFreshHead(query: LogQuery, generation: Int) async throws -> [LogEntry]? {
        let known = Set((self.pending + self.items).map { entry in return entry.id })
        var fresh: [LogEntry] = []
        var cursor: LogCursor?

        // shortcut: up to 10 new pages per refresh, then the feed restarts, raise on complaints
        for _ in 0..<Constants.gapPageLimit {
            let page = try await self.store.page(
                matching: query,
                after: cursor,
                limit: Constants.pageSize
            )

            // Stop reading here, the caller drops the stale response with its own check
            guard self.isCurrent(generation: generation, query: query) else {
                return []
            }

            let pageFresh = page.entries.filter { entry in
                return known.contains(entry.id) == false
            }
            fresh += pageFresh

            guard pageFresh.count == page.entries.count else {
                return fresh
            }

            // The log ended without known entries, so they were removed
            guard let next = page.next else {
                return nil
            }

            cursor = next
        }

        return nil
    }

    /// Accumulates new entries above earlier pending ones until the pill tap, skipping known ones
    func addPending(_ fresh: [LogEntry]) {
        // A refresh after stop() and a new one after start() can read the same entries
        let known = Set((self.pending + self.items).map { entry in return entry.id })
        let unknown = fresh.filter { entry in return known.contains(entry.id) == false }

        guard unknown.isEmpty == false else {
            return
        }

        self.pending = unknown + self.pending
    }

    /// Reloads the feed after the search delay, a new edit cancels the previous one
    func scheduleSearch() {
        self.searchTask?.cancel()

        let delay = FeedModel.nanoseconds(self.searchDelay)

        self.searchTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: delay)
            } catch {
                return
            }

            self?.restart()
        }
    }
}

// MARK: - Helpers

private extension FeedModel {
    /// Summary, counters and launches from one read
    struct Stats {
        /// Summary for the filters without a range
        let summary: LogSummary

        /// Level chip counters
        let levelCounts: [LogLevel: Int]

        /// Category chip counters
        let categoryCounts: [LogCategory: Int]

        /// Number of entries matching all filters
        let shownCount: Int

        /// Number of entries in the whole log
        let totalCount: Int

        /// Launches by ID
        let launches: [UUID: LogLaunch]

        /// Current launch errors and slow requests, nil if there are none
        let launchProblems: (errors: Int, slow: Int)?
    }

    /// Summary for chip counters, nil if the filter is inactive and the main summary fits
    static func chipSummary(
        store: any LogStore,
        query: LogQuery,
        isNeeded: Bool
    ) async throws -> LogSummary? {
        guard isNeeded else {
            return nil
        }

        return try await store.summary(matching: query, bucketCount: Constants.chipBucketCount)
    }

    /// Summary errors and slow requests, nil if there are neither
    static func problems(in summary: LogSummary) -> (errors: Int, slow: Int)? {
        let errors = summary.levels[LogLevel.error] ?? .zero

        guard errors > .zero || summary.slow > .zero else {
            return nil
        }

        return (errors: errors, slow: summary.slow)
    }

    /// Delay in nanoseconds for Task.sleep
    static func nanoseconds(_ seconds: TimeInterval) -> UInt64 {
        return UInt64(seconds * Constants.nanosecondsInSecond)
    }
}

// MARK: - Constants

private extension FeedModel {
    enum Constants {
        /// Feed page size
        static let pageSize = 100

        /// Interval count in chip and banner summaries, which need no histogram
        static let chipBucketCount = 1

        /// Pages of new entries read up to a known one before the feed restarts
        static let gapPageLimit = 10

        /// How many last rows trigger loading the next page
        static let prefetchDistance = 5

        /// Nanoseconds per second
        static let nanosecondsInSecond: TimeInterval = 1_000_000_000
    }
}
#endif
