#if os(iOS)
import Foundation
import Testing
@testable import MothCore
@testable import MothUI

/// Тесты модели ленты на хранилище в памяти
@MainActor
final class FeedModelTests {
    /// Имя набора UserDefaults, уникальное для каждого теста
    private let suite = "\(Fixtures.Constants.suitePrefix)\(UUID())"

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: self.suite)
    }

    /// Старт загружает первую страницу, сводку, счётчики и запуски
    @Test("Десять записей и старт → записи, сводка, счётчики и запуск загружены")
    func startLoadsFirstPageAndSummary() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        #expect(model.isLoading)

        await model.start()

        // Десять записей и запись о запуске
        #expect(model.items.count == 11)
        #expect(model.summary?.total == 11)
        #expect(model.shownCount == 11)
        #expect(model.totalCount == 11)
        #expect(model.launches[moth.launchID] != nil)
        #expect(model.isLoading == false)
        #expect(model.launchProblems == nil)
        model.stop()
    }

    /// Большой журнал не читается целиком, в ленте только первая страница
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

    /// Подгрузка добавляет следующие страницы в порядке журнала без повторов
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

    /// Смена фильтра сбрасывает курсор и грузит первую страницу под новый запрос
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

    /// Обновление, начатое до загрузки нового фильтра, не приносит записи и счётчики старого
    @Test("Смена фильтра и обновление до её загрузки → только записи нового фильтра")
    func refreshDuringRestartKeepsOnlyNewFilter() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        // Без задержки обновление начинается сразу, пока новый фильтр ещё грузится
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
        // Модель уже загружена, поэтому повторный старт только планирует обновление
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

    /// Новые записи вдали от начала копятся и встают сверху по showPending, хвост сохраняется
    @Test("Три страницы, пять новых записей и показ новых → новые сверху, 300 прежних на месте")
    func newEntriesWhileScrolledKeepLoadedTail() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(1_000, into: moth)
        await model.start()
        try await self.loadPages(2, into: model)
        model.setAtTop(false)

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

    /// Вдали от начала новые записи только считаются, лента не меняется
    @Test("Не у начала и пять новых записей → пять отложенных, лента прежняя")
    func newEntriesWhileAwayFromTopArePendingNotInserted() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        model.setAtTop(false)
        let loaded = model.items

        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)

        let isCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5 && model.totalCount == 16
        }

        #expect(isCounted)
        #expect(model.items == loaded)
        model.stop()
    }

    /// У начала ленты новые записи встают сверху сразу
    @Test("У начала и пять новых записей → новые сверху сразу, отложенных нет")
    func newEntriesAtTopAreInsertedImmediately() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        model.setAtTop(true)

        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)

        let isInserted = try await Fixtures.waitUntil {
            return model.items.count == 16
        }
        let messages = model.items.prefix(5).map { entry in return entry.message }

        #expect(isInserted)
        #expect(messages == self.newMessages(5))
        #expect(model.pendingCount == .zero)
        model.stop()
    }

    /// Пока палец на ленте у начала, новые записи копятся и после паузы, лента не сдвигается
    @Test("У начала, палец на ленте и пять новых записей → пять отложенных и после паузы")
    func entriesAtTopWhileTouchingArePending() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth, interactionGrace: Constants.grace)
        Fixtures.log(10, into: moth)
        await model.start()
        model.setAtTop(true)
        model.setTouching(true)
        let loaded = model.items

        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)

        let isCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5 && model.isRefreshing == false
        }
        let graceEnd = Date().addingTimeInterval(Constants.grace * 2)
        let isGraceOver = try await Fixtures.waitUntil {
            return Date() > graceEnd
        }

        #expect(isCounted)
        #expect(isGraceOver)
        #expect(model.items == loaded)
        #expect(model.pendingCount == 5)
        model.stop()
    }

    /// После отпускания пальца и паузы отложенные записи у начала встают сверху сами
    @Test("У начала, палец отпущен и пять отложенных → сразу отложены, после паузы сверху")
    func entriesAtTopAfterGraceMergeAutomatically() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth, interactionGrace: Constants.grace)
        Fixtures.log(10, into: moth)
        await model.start()
        model.setAtTop(true)
        model.setTouching(true)
        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)
        let isCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5
        }

        model.setTouching(false)
        #expect(model.pendingCount == 5)

        let isMerged = try await Fixtures.waitUntil {
            return model.items.count == 16 && model.pendingCount == .zero
        }
        let messages = model.items.prefix(5).map { entry in return entry.message }

        #expect(isCounted)
        #expect(isMerged)
        #expect(messages == self.newMessages(5))
        model.stop()
    }

    /// Нажатие на плашку показывает отложенные записи сразу, не дожидаясь конца паузы
    @Test("У начала, касание и пять отложенных, нажатие на плашку → новые сверху сразу")
    func pillShowsPendingImmediatelyDespiteGrace() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth, interactionGrace: Constants.longGrace)
        Fixtures.log(10, into: moth)
        await model.start()
        model.setAtTop(true)
        model.setTouching(true)
        model.setTouching(false)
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

    /// Возврат к началу ленты сразу показывает отложенные записи
    @Test("Пять отложенных и возврат к началу → новые сверху, отложенных нет")
    func returningToTopShowsPending() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        model.setAtTop(false)
        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)
        let isCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5
        }

        model.setAtTop(true)
        let messages = model.items.prefix(5).map { entry in return entry.message }

        #expect(isCounted)
        #expect(messages == self.newMessages(5))
        #expect(model.items.count == 16)
        #expect(model.pendingCount == .zero)
        model.stop()
    }

    /// Скрытая лента у начала копит новые записи и показывает их только при возврате
    @Test("Лента скрыта у начала и пять новых записей → отложены, после возврата сверху")
    func hiddenFeedAtTopKeepsEntriesPendingUntilShown() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        model.setAtTop(true)
        model.setVisible(false)
        let loaded = model.items

        Fixtures.log(5, into: moth, prefix: Constants.newPrefix)

        let isCounted = try await Fixtures.waitUntil {
            return model.pendingCount == 5 && model.totalCount == 16
        }
        #expect(isCounted)
        #expect(model.items == loaded)

        model.setVisible(true)
        let messages = model.items.prefix(5).map { entry in return entry.message }

        #expect(messages == self.newMessages(5))
        #expect(model.items.count == 16)
        #expect(model.pendingCount == .zero)
        model.stop()
    }

    /// Несколько порций отложенных записей показываются сверху одним блоком без повторов
    @Test("Две порции отложенных и показ → восемь новых сверху по порядку, без дублей")
    func showPendingInsertsAboveWithoutDuplicates() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(10, into: moth)
        await model.start()
        model.setAtTop(false)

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

    /// Больше страницы новых записей дочитываются до знакомой, загруженный хвост сохраняется
    @Test("Три страницы и 150 новых записей → все 450 по порядку, без дублей и перезапуска")
    func burstOverPageFillsGapWithoutRestart() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(1_000, into: moth)
        await model.start()
        try await self.loadPages(2, into: model)
        #expect(model.items.count == 300)
        // Без подписки все 150 записей попадают в одно обновление при повторном старте
        model.stop()
        Fixtures.log(150, into: moth, prefix: Constants.newPrefix)
        _ = try await moth.entries()

        await model.start()

        let isFilled = try await Fixtures.waitUntil {
            return model.items.count == 450 && model.totalCount == 1_151
        }
        let expected = try await moth.entries().prefix(450).map { entry in return entry.id }
        let ids = model.items.map { entry in return entry.id }

        #expect(isFilled)
        #expect(ids == expected)
        #expect(Set(ids).count == 450)
        model.stop()
    }

    /// Без знакомых записей в начале журнала лента перечитывается с первой страницы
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

    /// Очистка категории в настройках не трогает скрытую ленту, при возврате её записей нет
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

    /// Быстрые правки поиска дают ленту по последнему тексту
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

    /// Очистка журнала при фильтре уровня обнуляет ленту, сводку и оба счётчика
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

    /// Очистка журнала сбрасывает выбранный диапазон времени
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

    /// Баннер считает ошибки и медленные запросы только с записи о текущем запуске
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

    /// Баннер считает по запуску, а не по записи о нём, которую удаляет очистка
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

    /// Начало запуска для «Весь запуск»: запись о запуске, после её удаления – первая запись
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

    /// Кнопки баннера включают фильтр ошибок и фильтр медленных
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

    /// Счётчики плашек группы считаются без её собственного фильтра, но с остальными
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

        // Запись о запуске в lifecycle и запись network не проходят фильтр категории
        #expect(isFiltered)
        #expect(model.count(of: LogLevel.info) == 5)
        #expect(model.count(of: LogLevel.error) == 3)
        #expect(model.count(of: LogLevel.debug) == .zero)
        #expect(model.count(of: LogCategory.general) == 3)
        #expect(model.count(of: LogCategory.network) == .zero)
        #expect(model.summary?.total == 3)
        model.stop()
    }

    /// Диапазон полосы становится since и until запроса, сводка его не учитывает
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

    /// Разделитель стоит перед первой записью каждой серии одного запуска
    @Test("Серии запусков → разделитель перед каждой, без версии или запуска – только дата")
    func launchSeparatorsMarkEachLaunchRun() {
        let known = UUID()
        let unknown = UUID()
        let bare = UUID()
        let launch = LogLaunch(
            id: known,
            date: Date(timeIntervalSince1970: Constants.rangeStart),
            metadata: [LaunchInfo.appVersionKey: "1.2", LaunchInfo.buildKey: "34"]
        )
        let bareLaunch = LogLaunch(
            id: bare,
            date: Date(timeIntervalSince1970: Constants.rangeStart),
            metadata: [:]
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

// MARK: - Вспомогательные методы

private extension FeedModelTests {
    /// Создаёт модель с короткими задержками поиска и обновления и заданной паузой после касания
    func makeModel(
        moth: Moth,
        interactionGrace: TimeInterval = Constants.grace
    ) -> FeedModel {
        return FeedModel(
            store: moth,
            searchDelay: Fixtures.Constants.delay,
            refreshDelay: Fixtures.Constants.delay,
            interactionGrace: interactionGrace
        )
    }

    /// Подгружает заданное число следующих страниц
    func loadPages(_ count: Int, into model: FeedModel) async throws {
        for _ in 0..<count {
            let last = try #require(model.items.last)
            await model.loadMoreIfNeeded(after: last)
        }
    }

    /// Сообщения новых записей от последней к первой, как в ленте «сначала новые»
    func newMessages(_ count: Int) -> [String] {
        return (0..<count).reversed().map { index in
            return "\(Constants.newPrefix) \(index)"
        }
    }

    /// Пишет успешный запрос с длительностью ровно на пороге медленных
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

// MARK: - Константы

private extension FeedModelTests {
    enum Constants {
        /// Префикс сообщений записей, добавленных после загрузки
        static let newPrefix = "New"

        /// Текст поиска и префикс подходящих записей
        static let searchText = "xyz"

        /// Префикс записей, которые подходят только под начало текста поиска
        static let otherText = "xyq"

        /// Начало диапазона, задолго до записей
        static let rangeStart: TimeInterval = 100

        /// Конец диапазона, задолго до записей
        static let rangeEnd: TimeInterval = 200

        /// Адрес запроса в тестах баннера
        static let requestURL = "https://example.com/api"

        /// Успешный код ответа
        static let okStatus = 200

        /// Короткая пауза после касания ленты в секундах
        static let grace: TimeInterval = 0.05

        /// Пауза после касания, которая не кончится за время теста
        static let longGrace: TimeInterval = 60
    }
}
#endif
