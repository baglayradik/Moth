#if os(iOS)
import Foundation
import MothCore

/// Модель ленты
@MainActor
final class FeedModel: ObservableObject {
    /// Загруженные записи в порядке ленты, только прочитанные страницы
    @Published private(set) var items: [LogEntry] = []

    /// Сводка по фильтрам без диапазона, nil – ещё не загружена
    @Published private(set) var summary: LogSummary?

    /// Счётчики плашек уровней: сводка без фильтра уровней
    @Published private(set) var levelCounts: [LogLevel: Int] = [:]

    /// Счётчики плашек категорий: сводка без фильтра категорий
    @Published private(set) var categoryCounts: [LogCategory: Int] = [:]

    /// Число записей под все фильтры, X в «Показано X из Y»
    @Published private(set) var shownCount = Int.zero

    /// Число записей во всём журнале, Y в «Показано X из Y»
    @Published private(set) var totalCount = Int.zero

    /// Запуски приложения по идентификатору
    @Published private(set) var launches: [UUID: LogLaunch] = [:]

    /// Ошибки и медленные запросы текущего запуска без фильтров, nil – их нет
    @Published private(set) var launchProblems: (errors: Int, slow: Int)?

    /// Число новых записей, отложенных до показа, пока лента не у начала
    @Published private(set) var pendingCount = Int.zero

    /// Идёт ли загрузка страницы, до первой загрузки тоже да, чтобы пустое состояние не мигало
    @Published private(set) var isLoading = true

    /// Текст последней ошибки, nil – ошибки нет
    @Published var errorText: String?

    /// Выбранные уровни, пустой набор – все уровни
    @Published var levels: Set<LogLevel> = [] {
        didSet { self.restart() }
    }

    /// Выбранные категории, пустой набор – все категории
    @Published var categories: Set<LogCategory> = [] {
        didSet { self.restart() }
    }

    /// Только медленные сетевые запросы
    @Published var isSlowOnly = false {
        didSet { self.restart() }
    }

    /// Текст поиска, лента перечитывается с задержкой
    @Published var searchText = String() {
        didSet { self.scheduleSearch() }
    }

    /// Выбранный на полосе активности диапазон дат
    @Published var range: Range<Date>? {
        didSet { self.restart() }
    }

    /// Порядок ленты
    @Published var order = LogOrder.newestFirst {
        didSet { self.restart() }
    }

    /// Часовой пояс времени записей, выбранный в настройках
    @Published private(set) var timeZone: TimeZone

    /// Логгер, из которого читается журнал
    let store: any LogStore

    /// Задержка поиска после правки текста в секундах
    private let searchDelay: TimeInterval

    /// Задержка обновления после изменения журнала в секундах
    private let refreshDelay: TimeInterval

    /// Пауза после касания, пока новые записи у начала копятся, в секундах
    private let interactionGrace: TimeInterval

    /// Запрос, которым загружены записи и курсоры
    private var loadedQuery = LogQuery()

    /// Курсор, после которого запрошена последняя загруженная страница
    private var lastPageCursor: LogCursor?

    /// Курсор следующей страницы, nil – лента загружена до конца
    private var nextCursor: LogCursor?

    /// Поколение загрузки, растёт при каждом перезапуске, ответы прошлых поколений отбрасываются
    private var generation = Int.zero

    /// Загрузка первой страницы
    private var loadTask: Task<Void, Never>?

    /// Отложенный поиск
    private var searchTask: Task<Void, Never>?

    /// Отложенное обновление по изменению журнала
    private var refreshTask: Task<Void, Never>?

    /// Подписка на изменения журнала
    private var changesTask: Task<Void, Never>?

    /// Ожидание конца паузы после касания, затем отложенные записи встают у начала
    private var holdTask: Task<Void, Never>?

    /// Время последнего касания ленты
    private var lastInteraction = Date.distantPast

    /// Лежит ли палец на ленте
    private var isTouching = false

    /// Пришли ли изменения журнала, пока обновление уже читало данные
    private var isRefreshPending = false

    /// Новые записи над лентой в её порядке, ждут показа, пока лента не у начала
    private var pending: [LogEntry] = [] {
        didSet { self.pendingCount = self.pending.count }
    }

    /// У начала ли лента, там новые записи встают сразу
    private(set) var isAtTop = true

    /// Видна ли лента, а не карточка записи или настройки поверх неё
    private var isVisible = true

    /// Очищен ли журнал, пока лента была скрыта, при возврате она перечитывается
    private(set) var isClearedWhileHidden = false

    /// Создаёт модель ленты с задержками поиска и обновления и паузой после касания
    init(
        store: any LogStore,
        searchDelay: TimeInterval = 0.25,
        refreshDelay: TimeInterval = 0.3,
        interactionGrace: TimeInterval = Constants.interactionGrace
    ) {
        self.store = store
        self.timeZone = store.timeZone
        self.searchDelay = searchDelay
        self.refreshDelay = refreshDelay
        self.interactionGrace = interactionGrace
    }

    /// Сохраняет часовой пояс в логгере и показывает в нём время всех экранов
    func setTimeZone(_ timeZone: TimeZone) {
        self.store.setTimeZone(timeZone)
        self.timeZone = timeZone
    }

    /// Подписывается на изменения и загружает ленту, при повторном показе обновляет начало
    func start() async {
        self.subscribeToChanges()

        guard self.summary == nil else {
            self.scheduleRefresh()
            return
        }

        await self.refresh()
    }

    /// Снимает подписку на изменения и отменяет отложенное обновление
    func stop() {
        self.changesTask?.cancel()
        self.changesTask = nil
        self.refreshTask?.cancel()
        self.refreshTask = nil
        self.isRefreshPending = false
        self.cancelHold()
    }

    /// Идёт ли обновление по изменениям журнала, вместе с задержкой перед ним
    var isRefreshing: Bool {
        return self.refreshTask != nil
    }

    /// Загружает следующую страницу, если запись среди последних загруженных
    func loadMoreIfNeeded(after entry: LogEntry) async {
        let isNearEnd = self.items.suffix(Constants.prefetchDistance).contains { item in
            return item.id == entry.id
        }

        guard isNearEnd, let cursor = self.nextCursor else {
            return
        }

        await self.loadPage(after: cursor)
    }

    /// Перечитывает ленту с первой страницы и счётчики
    func refresh() async {
        self.restart()
        await self.loadTask?.value
    }

    /// Удаляет весь журнал, сбрасывает диапазон и перечитывает ленту
    func clearJournal() async throws {
        try await self.store.clear(matching: LogQuery())
        // Присваивание диапазона перезапускает ленту даже без смены значения
        self.range = nil
        await self.loadTask?.value
    }

    /// Запоминает, у начала ли лента, у начала показывает отложенные записи, если ленту не трогают
    func setAtTop(_ isAtTop: Bool) {
        self.isAtTop = isAtTop
        self.showPendingIfIdle()
    }

    /// Запоминает, лежит ли палец на ленте, отпускание тоже касание и запускает паузу
    func setTouching(_ isTouching: Bool) {
        self.isTouching = isTouching
        self.lastInteraction = Date()
        self.showPendingIfIdle()
    }

    /// Вставляет отложенные новые записи сверху ленты без повторов
    func showPending() {
        let known = Set(self.items.map { item in return item.id })

        self.items = self.pending.filter { entry in
            return known.contains(entry.id) == false
        } + self.items
        self.pending = []
    }

    /// Запоминает, видна ли лента, при возврате перечитывает её после очистки или показывает новые
    func setVisible(_ visible: Bool) {
        self.isVisible = visible

        guard visible else {
            return
        }

        guard self.isClearedWhileHidden == false else {
            self.restart()
            return
        }

        self.showPendingIfIdle()
    }
}

// MARK: - Загрузка

private extension FeedModel {
    /// Отменяет текущую загрузку и грузит первую страницу под текущие фильтры
    func restart() {
        self.generation += 1
        self.loadTask?.cancel()
        self.searchTask?.cancel()
        self.refreshTask?.cancel()
        self.refreshTask = nil
        self.isRefreshPending = false
        self.isClearedWhileHidden = false
        self.pending = []
        self.cancelHold()
        self.isLoading = true

        let generation = self.generation
        let query = self.query

        self.loadTask = Task { [weak self] in
            await self?.loadFirstPage(query: query, generation: generation)
        }
    }

    /// Загружает первую страницу и счётчики, применяет их, только если поколение не сменилось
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

    /// Дописывает страницу после курсора в конец ленты без повторов, одна загрузка за раз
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

    /// Читает сводку без диапазона, счётчики плашек, оба счётчика и запуски
    func fetchStats(for query: LogQuery) async throws -> Stats {
        let store = self.store
        let summaryQuery = FeedModel.summaryQuery(for: query)
        var withoutLevels = summaryQuery
        withoutLevels.levels = nil
        var withoutCategories = summaryQuery
        withoutCategories.categories = nil

        async let summary = store.summary(matching: summaryQuery)
        // Без активного фильтра его счётчики совпадают с основной сводкой, лишний запрос не нужен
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
        // По идентификатору запуска, запись о нём удаляется очисткой и вытесняется первой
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

    /// Публикует сводку, счётчики и запуски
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

// MARK: - Живые обновления

private extension FeedModel {
    /// Подписывается на изменения журнала заново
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

    /// Очистка перезапускает видимую ленту или ждёт её возврата, новая запись планирует обновление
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

    /// Планирует обновление после задержки, одно за раз, события во время чтения дают ещё одно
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

            // События во время задержки уже войдут в это чтение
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

    /// Обновляет счётчики и новые записи: сверху при «сначала новые», снизу у загруженной до конца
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

                // Пустой ленте нечего сдвигать, первая страница встаёт сразу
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

                // shortcut: при идущей подгрузке хвост ждёт события, дописывать сразу, если заметно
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

    /// Ответ ещё актуален: поколение то же и запрос совпадает с нужным по фильтрам сейчас
    func isCurrent(generation: Int, query: LogQuery) -> Bool {
        // Отбрасывает и обновление, начатое до прихода первой страницы перезапуска
        return generation == self.generation && query == self.query
    }

    /// Новые записи начала ленты до первой знакомой, nil – знакомые удалены или новых слишком много
    func fetchFreshHead(query: LogQuery, generation: Int) async throws -> [LogEntry]? {
        let known = Set((self.pending + self.items).map { entry in return entry.id })
        var fresh: [LogEntry] = []
        var cursor: LogCursor?

        // shortcut: до 10 страниц новых за обновление, дальше лента с начала, поднять при жалобах
        for _ in 0..<Constants.gapPageLimit {
            let page = try await self.store.page(
                matching: query,
                after: cursor,
                limit: Constants.pageSize
            )

            // Дальше не читать, устаревший ответ вызывающий отбросит своей проверкой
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

            // Журнал кончился без знакомых записей – они удалены
            guard let next = page.next else {
                return nil
            }

            cursor = next
        }

        return nil
    }

    /// Копит новые записи над прежними отложенными, у начала видимой ленты показывает их
    func addPending(_ fresh: [LogEntry]) {
        guard fresh.isEmpty == false else {
            return
        }

        self.pending = fresh + self.pending
        self.showPendingIfIdle()
    }

    /// Перечитывает ленту после задержки поиска, новая правка отменяет прошлую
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

// MARK: - Пауза после касания

private extension FeedModel {
    /// Сколько секунд ещё длится пауза после последнего касания
    var graceRemaining: TimeInterval {
        return self.interactionGrace - Date().timeIntervalSince(self.lastInteraction)
    }

    /// Показывает отложенные у начала видимой ленты, пока её трогают – ждёт конца паузы
    func showPendingIfIdle() {
        guard self.isAtTop, self.isVisible, self.pending.isEmpty == false else {
            return
        }

        guard self.isTouching == false, self.graceRemaining <= .zero else {
            self.scheduleHoldEnd()
            return
        }

        self.showPending()
    }

    /// Ждёт конца паузы одной задачей, пока палец на ленте – ждёт отпускания
    func scheduleHoldEnd() {
        guard self.holdTask == nil, self.isTouching == false else {
            return
        }

        self.holdTask = Task { [weak self] in
            // Новые касания во время ожидания продлевают паузу
            while let remaining = self?.graceRemaining, remaining > .zero {
                do {
                    try await Task.sleep(nanoseconds: FeedModel.nanoseconds(remaining))
                } catch {
                    return
                }
            }

            guard Task.isCancelled == false, let self = self else {
                return
            }

            self.holdTask = nil
            self.showPendingIfIdle()
        }
    }

    /// Отменяет ожидание конца паузы
    func cancelHold() {
        self.holdTask?.cancel()
        self.holdTask = nil
    }
}

// MARK: - Помощники

private extension FeedModel {
    /// Сводка, счётчики и запуски одного чтения
    struct Stats {
        /// Сводка по фильтрам без диапазона
        let summary: LogSummary

        /// Счётчики плашек уровней
        let levelCounts: [LogLevel: Int]

        /// Счётчики плашек категорий
        let categoryCounts: [LogCategory: Int]

        /// Число записей под все фильтры
        let shownCount: Int

        /// Число записей во всём журнале
        let totalCount: Int

        /// Запуски по идентификатору
        let launches: [UUID: LogLaunch]

        /// Ошибки и медленные запросы текущего запуска, nil – их нет
        let launchProblems: (errors: Int, slow: Int)?
    }

    /// Сводка для счётчиков плашек, nil – фильтр не активен и подходит основная сводка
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

    /// Ошибки и медленные запросы сводки, nil – нет ни тех, ни других
    static func problems(in summary: LogSummary) -> (errors: Int, slow: Int)? {
        let errors = summary.levels[LogLevel.error] ?? .zero

        guard errors > .zero || summary.slow > .zero else {
            return nil
        }

        return (errors: errors, slow: summary.slow)
    }

    /// Задержка в наносекундах для Task.sleep
    static func nanoseconds(_ seconds: TimeInterval) -> UInt64 {
        return UInt64(seconds * Constants.nanosecondsInSecond)
    }
}

// MARK: - Константы

private extension FeedModel {
    enum Constants {
        /// Размер страницы ленты
        static let pageSize = 100

        /// Интервалов в сводках плашек и баннера, гистограмма у них не нужна
        static let chipBucketCount = 1

        /// Сколько страниц новых записей дочитывается до знакомой, дальше лента с начала
        static let gapPageLimit = 10

        /// За сколько последних строк начинается подгрузка
        static let prefetchDistance = 5

        /// Пауза после касания по умолчанию, пока новые записи у начала копятся
        static let interactionGrace: TimeInterval = 5

        /// Наносекунд в секунде
        static let nanosecondsInSecond: TimeInterval = 1_000_000_000
    }
}
#endif
