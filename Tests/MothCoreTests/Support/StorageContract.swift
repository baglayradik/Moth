import Foundation
import Testing
@testable import MothCore

/// Реализации хранилища, которые проверяет общий контракт
enum StorageKind: CaseIterable, Sendable {
    /// Хранилище в памяти
    case inMemory

    /// База SQLite во временном каталоге
    case sqlite
}

/// Идентификаторы записей в том же порядке
private func ids(_ entries: [LogEntry]) -> [UUID] {
    return entries.map { entry in return entry.id }
}

/// Контракт, которому подчиняется каждая реализация хранилища
@Suite final class StorageContract: Sendable {
    /// Временный каталог базы SQLite, удаляется после теста
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    deinit {
        try? FileManager.default.removeItem(at: self.directory)
    }

    /// Создаёт хранилище указанной реализации для теста
    func makeStorage(_ kind: StorageKind) throws -> any LogStorage {
        switch kind {
        case .inMemory:
            return InMemoryLogStorage(limit: Constants.storageLimit)

        case .sqlite:
            return SQLiteLogStorage(directory: self.directory)
        }
    }

    // MARK: - Порядок и страницы

    @Test("Appended entries are returned newest first", arguments: StorageKind.allCases)
    func appendedEntriesAreReturnedNewestFirst(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let list = StorageContract.entriesOneSecondApart(count: 3)
        try await storage.append([list[1], list[0], list[2]])

        let result = try await storage.entries(matching: LogQuery())

        #expect(ids(result) == [list[2].id, list[1].id, list[0].id])
    }

    @Test("Equal dates keep insertion order", arguments: StorageKind.allCases)
    func equalDatesKeepInsertionOrder(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let first = Fixtures.entry(message: "a")
        let second = Fixtures.entry(message: "b")
        try await storage.append([first])
        try await storage.append([second])

        let result = try await storage.entries(matching: LogQuery(order: .oldestFirst))

        #expect(ids(result) == [first.id, second.id])
    }

    @Test("Limit and offset paginate from the newest", arguments: StorageKind.allCases)
    func limitAndOffsetPaginate(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let list = StorageContract.entriesOneSecondApart(count: 10)
        try await storage.append(list)

        let result = try await storage.entries(matching: LogQuery(limit: 3, offset: 3))

        #expect(ids(result) == [list[6].id, list[5].id, list[4].id])
    }

    @Test(
        "Newest first pages join without gaps when equal dates straddle the boundary",
        arguments: StorageKind.allCases
    )
    func newestFirstPagesJoinWithoutGaps(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let list = StorageContract.entriesWithTiedDates()
        try await storage.append(list)
        let query = LogQuery(order: .newestFirst)

        var collected: [LogEntry] = []
        var cursor: LogCursor?

        repeat {
            let page = try await storage.page(
                matching: query,
                after: cursor,
                limit: Constants.pageSize
            )
            collected += page.entries
            cursor = page.next
        } while cursor != nil

        let expected = try await storage.entries(matching: query)

        #expect(Set(ids(collected)).count == list.count)
        #expect(ids(collected) == ids(expected))
    }

    /// Курсор не сбрасывает фильтр запроса: все страницы содержат только подходящие записи
    @Test("Page with filter and cursor keeps the filter", arguments: StorageKind.allCases)
    func pageWithFilterAndCursorKeepsFilter(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let list = (0..<Constants.filteredTotal).map { index in
            return Fixtures.entry(
                category: index.isMultiple(of: 2) ? .network : .general,
                date: Fixtures.Constants.baseDate.addingTimeInterval(Double(index))
            )
        }
        try await storage.append(list)
        let query = LogQuery(categories: [.network], order: .newestFirst)

        var collected: [LogEntry] = []
        var cursor: LogCursor?

        repeat {
            let page = try await storage.page(
                matching: query,
                after: cursor,
                limit: Constants.filteredPageSize
            )
            collected += page.entries
            cursor = page.next
        } while cursor != nil

        let expected = try await storage.entries(matching: query)

        #expect(collected.count == Constants.filteredTotal / 2)
        #expect(collected.allSatisfy { entry in return entry.category == .network })
        #expect(ids(collected) == ids(expected))
    }

    @Test("Newest first paging survives inserts at the head", arguments: StorageKind.allCases)
    func newestFirstPagingSurvivesInsertsAtHead(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let list = StorageContract.entriesOneSecondApart(count: Constants.pagedCount)
        try await storage.append(list)
        let query = LogQuery(order: .newestFirst)

        let first = try await storage.page(
            matching: query,
            after: nil,
            limit: Constants.pageSize
        )
        let fresh = (0..<Constants.insertedCount).map { index in
            return Fixtures.entry(
                date: Fixtures.Constants.baseDate.addingTimeInterval(Double(100 + index))
            )
        }
        try await storage.append(fresh)

        var collected = first.entries
        var cursor = first.next

        while let after = cursor {
            let page = try await storage.page(
                matching: query,
                after: after,
                limit: Constants.pageSize
            )
            collected += page.entries
            cursor = page.next
        }

        #expect(ids(collected) == ids(list.reversed()))
    }

    // MARK: - Фильтры

    @Test(
        "Category, level and launch filters each return the expected entries",
        arguments: StorageKind.allCases
    )
    func filtersByCategoryLevelAndLaunch(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let otherLaunch = UUID()
        let baseDate = Fixtures.Constants.baseDate
        let a = Fixtures.entry(level: .info, category: "a", date: baseDate)
        let b = Fixtures.entry(level: .error, category: "b", date: baseDate.addingTimeInterval(1))
        let c = Fixtures.entry(
            level: .info,
            category: "a",
            date: baseDate.addingTimeInterval(2),
            launchID: otherLaunch
        )
        try await storage.append([a, b, c])

        #expect(ids(try await storage.entries(matching: LogQuery(categories: ["b"]))) == [b.id])
        #expect(ids(try await storage.entries(matching: LogQuery(levels: [.info]))) == [c.id, a.id])
        #expect(ids(try await storage.entries(matching: LogQuery(launchID: otherLaunch))) == [c.id])
    }

    @Test("Problems only returns warnings and errors", arguments: StorageKind.allCases)
    func problemsOnlyReturnsWarningsAndErrors(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let list = [LogLevel.debug, .info, .warning, .error].enumerated().map { pair in
            return Fixtures.entry(
                level: pair.element,
                date: Fixtures.Constants.baseDate.addingTimeInterval(Double(pair.offset))
            )
        }
        try await storage.append(list)

        let result = try await storage.entries(matching: LogQuery(problemsOnly: true))

        #expect(ids(result) == [list[3].id, list[2].id])
    }

    @Test("Min duration keeps only slow network entries", arguments: StorageKind.allCases)
    func minDurationKeepsOnlySlowNetworkEntries(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let durations: [TimeInterval?] = [0.5, 1, 2, nil]
        let list = durations.enumerated().map { pair in
            return Fixtures.entry(
                category: .network,
                date: Fixtures.Constants.baseDate.addingTimeInterval(Double(pair.offset)),
                network: Fixtures.network(duration: pair.element)
            )
        }
        try await storage.append(list + [Fixtures.entry(message: "Not network")])

        let result = try await storage.entries(matching: LogQuery(minDuration: 1))

        #expect(ids(result) == [list[2].id, list[1].id])
    }

    @Test("Since is inclusive and until is exclusive", arguments: StorageKind.allCases)
    func sinceIsInclusiveUntilIsExclusive(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let baseDate = Fixtures.Constants.baseDate
        let list = StorageContract.entriesOneSecondApart(count: 3)
        try await storage.append(list)

        let result = try await storage.entries(
            matching: LogQuery(
                since: baseDate.addingTimeInterval(1),
                until: baseDate.addingTimeInterval(2)
            )
        )

        #expect(ids(result) == [list[1].id])
    }

    // MARK: - Поиск

    @Test("Search matches URL substring ignoring case", arguments: StorageKind.allCases)
    func searchMatchesURLSubstringCaseInsensitive(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let hit = Fixtures.entry(network: Fixtures.network(url: "https://api.test/v1/User/Profile"))
        try await storage.append([hit, Fixtures.entry()])

        let result = try await storage.entries(matching: LogQuery(text: "user/prof"))

        #expect(ids(result) == [hit.id])
    }

    @Test("Search matches Cyrillic ignoring case", arguments: StorageKind.allCases)
    func searchMatchesCyrillicCaseInsensitive(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let hit = Fixtures.entry(message: "Оплата Прошла")
        try await storage.append([hit, Fixtures.entry()])

        let result = try await storage.entries(matching: LogQuery(text: "оплата"))

        #expect(ids(result) == [hit.id])
    }

    @Test("Search matches payload value", arguments: StorageKind.allCases)
    func searchMatchesPayloadValue(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let hit = Fixtures.entry(
            payload: AnyLogPayload(
                LogValue.object(["order": LogValue.string("A-1234")])
            )
        )
        try await storage.append([hit, Fixtures.entry()])

        let result = try await storage.entries(matching: LogQuery(text: "a-1234"))

        #expect(ids(result) == [hit.id])
    }

    @Test("Search shorter than three characters still matches", arguments: StorageKind.allCases)
    func searchShorterThanThreeCharactersStillMatches(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let hit = Fixtures.entry(message: "payment")
        try await storage.append([hit, Fixtures.entry(message: "other")])

        let result = try await storage.entries(matching: LogQuery(text: "pa"))

        #expect(ids(result) == [hit.id])
    }

    @Test("Search treats percent and underscore literally", arguments: StorageKind.allCases)
    func searchTreatsPercentAndUnderscoreLiterally(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let hit = Fixtures.entry(message: "user_id 100%")
        try await storage.append([hit, Fixtures.entry(message: "userxid 1000")])

        let underscore = try await storage.entries(matching: LogQuery(text: "user_id"))
        let percent = try await storage.entries(matching: LogQuery(text: "100%"))

        #expect(ids(underscore) == [hit.id])
        #expect(ids(percent) == [hit.id])
    }

    @Test("Search with LIKE wildcards is literal", arguments: StorageKind.allCases)
    func searchWithLikeWildcardsIsLiteral(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let hit = Fixtures.entry(message: "discount 50%")
        try await storage.append([hit, Fixtures.entry(message: "discount 500")])

        let result = try await storage.entries(matching: LogQuery(text: "50%"))

        #expect(ids(result) == [hit.id])
    }

    @Test("Search after remove does not match removed entries", arguments: StorageKind.allCases)
    func searchAfterRemoveDoesNotMatchRemovedEntries(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let removed = Fixtures.entry(message: Constants.removedWord)
        let kept = Fixtures.entry(message: "kept")
        try await storage.append([removed])
        try await storage.remove(matching: LogQuery(text: Constants.removedWord))
        try await storage.append([kept])

        let removedWord = try await storage.entries(matching: LogQuery(text: Constants.removedWord))
        let all = try await storage.entries(matching: LogQuery())

        #expect(removedWord.isEmpty)
        #expect(ids(all) == [kept.id])
    }

    // MARK: - Сводка

    /// Сводка считает записи по уровням, категориям и медленным запросам
    @Test("Summary counts levels, categories and slow requests", arguments: StorageKind.allCases)
    func summaryCountsLevelsCategoriesAndSlow(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let durations: [TimeInterval?] = [0.5, Constants.slowThreshold, 2, nil]
        let network = durations.enumerated().map { pair in
            return Fixtures.entry(
                level: pair.offset == 3 ? .error : .info,
                category: .network,
                date: Fixtures.Constants.baseDate.addingTimeInterval(Double(pair.offset)),
                network: Fixtures.network(duration: pair.element)
            )
        }
        try await storage.append(network + [Fixtures.entry(level: .warning)])

        let summary = try await storage.summary(
            matching: LogQuery(limit: 1, offset: 2),
            bucketCount: 4,
            slowThreshold: Constants.slowThreshold
        )

        #expect(summary.total == 5)
        #expect(summary.levels == [.info: 3, .error: 1, .warning: 1])
        #expect(summary.categories == [.network: 4, .general: 1])
        #expect(summary.slow == 2)
    }

    /// Запись на границе интервала попадает в один интервал, а последняя запись не выпадает
    @Test("Summary buckets cover the period half open", arguments: StorageKind.allCases)
    func summaryBucketsCoverPeriodHalfOpen(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let baseDate = Fixtures.Constants.baseDate
        // Период 0...4 с, два интервала: [0, 2.0005) и [2.0005, 4.001)
        let offsets: [TimeInterval] = [0, 2, 2.001, 4]
        let levels: [LogLevel] = [.warning, .error, .info, .error]
        let list = zip(offsets, levels).map { offset, level in
            return Fixtures.entry(level: level, date: baseDate.addingTimeInterval(offset))
        }
        try await storage.append(list)

        let summary = try await storage.summary(
            matching: LogQuery(),
            bucketCount: 2,
            slowThreshold: Constants.slowThreshold
        )

        #expect(summary.buckets.map(\.total) == [2, 2])
        #expect(summary.buckets.map(\.warnings) == [1, .zero])
        #expect(summary.buckets.map(\.errors) == [1, 1])
        #expect(summary.buckets[0].from == baseDate)
        #expect(summary.buckets[0].to == summary.buckets[1].from)
        #expect(abs(summary.buckets[1].to.timeIntervalSince(baseDate) - 4.001) < Constants.epsilon)
        #expect(summary.buckets.map(\.total).reduce(.zero, +) == summary.total)
    }

    /// Запись ровно на внутренней границе интервалов попадает в правый интервал
    @Test(
        "Summary puts an entry exactly on the boundary into the right bucket",
        arguments: StorageKind.allCases
    )
    func summaryPutsBoundaryEntryIntoRightBucket(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let baseDate = Fixtures.Constants.baseDate
        // Период 0...3.999 с, ширина интервала (3.999 + 0.001) / 2 = 2.0, граница ровно на 2.0
        let offsets: [TimeInterval] = [0, 1, 2, 3.999]
        let list = offsets.map { offset in
            return Fixtures.entry(date: baseDate.addingTimeInterval(offset))
        }
        try await storage.append(list)

        let summary = try await storage.summary(
            matching: LogQuery(),
            bucketCount: 2,
            slowThreshold: Constants.slowThreshold
        )

        #expect(summary.buckets.map(\.total) == [2, 2])
        #expect(summary.buckets[1].from == list[2].date)
    }

    /// Пустые периоды входят в гистограмму, чтобы на ленте были видны промежутки
    @Test("Summary keeps empty buckets as gaps", arguments: StorageKind.allCases)
    func summaryKeepsEmptyBucketsAsGaps(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let baseDate = Fixtures.Constants.baseDate
        try await storage.append([
            Fixtures.entry(date: baseDate),
            Fixtures.entry(date: baseDate.addingTimeInterval(10)),
        ])

        let summary = try await storage.summary(
            matching: LogQuery(),
            bucketCount: 5,
            slowThreshold: Constants.slowThreshold
        )

        #expect(summary.buckets.map(\.total) == [1, .zero, .zero, .zero, 1])
    }

    /// Без записей нет ни счётчиков, ни интервалов
    @Test("Summary of an empty query is empty", arguments: StorageKind.allCases)
    func summaryOfEmptyQueryIsEmpty(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        try await storage.append([Fixtures.entry(level: .info)])

        let summary = try await storage.summary(
            matching: LogQuery(levels: [.error]),
            bucketCount: 10,
            slowThreshold: Constants.slowThreshold
        )

        #expect(summary.total == .zero)
        #expect(summary.buckets.isEmpty)
        #expect(summary.levels.isEmpty)
        #expect(summary.slow == .zero)
    }

    /// Записи с одной датой дают один интервал в миллисекунду без деления на ноль
    @Test("Summary of a single moment has one bucket", arguments: StorageKind.allCases)
    func summaryOfSingleMomentHasOneBucket(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        try await storage.append([Fixtures.entry(), Fixtures.entry(), Fixtures.entry()])

        let summary = try await storage.summary(
            matching: LogQuery(),
            bucketCount: 60,
            slowThreshold: Constants.slowThreshold
        )

        let bucket = try #require(summary.buckets.first)

        #expect(summary.buckets.count == 1)
        #expect(bucket.total == 3)
        #expect(abs(bucket.to.timeIntervalSince(bucket.from) - 0.001) < Constants.epsilon)
    }

    /// Короткий период не делится на интервалы мельче миллисекунды
    @Test("Short period gets at most one bucket per millisecond", arguments: StorageKind.allCases)
    func shortPeriodGetsAtMostOneBucketPerMillisecond(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let list = (0...Constants.shortPeriodMilliseconds).map { index in
            return Fixtures.entry(
                date: Fixtures.Constants.baseDate.addingTimeInterval(Double(index) / 1000)
            )
        }
        try await storage.append(list)

        let summary = try await storage.summary(
            matching: LogQuery(),
            bucketCount: 60,
            slowThreshold: Constants.slowThreshold
        )

        #expect(summary.buckets.count == Constants.shortPeriodMilliseconds + 1)
        #expect(summary.buckets.reduce(Int.zero) { sum, bucket in return sum + bucket.total }
            == summary.total)
    }

    /// Фильтры запроса, включая текст, длительность и даты, сужают сводку
    @Test("Summary respects every filter", arguments: StorageKind.allCases)
    func summaryRespectsFilters(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let baseDate = Fixtures.Constants.baseDate
        let list = [
            Fixtures.entry(message: "alpha", date: baseDate),
            Fixtures.entry(
                level: .error,
                message: "alpha beta",
                date: baseDate.addingTimeInterval(1)
            ),
            Fixtures.entry(
                category: .network,
                message: "alpha",
                date: baseDate.addingTimeInterval(2),
                network: Fixtures.network(duration: 3)
            ),
            Fixtures.entry(message: "alpha", date: baseDate.addingTimeInterval(3)),
        ]
        try await storage.append(list)

        let byText = try await storage.summary(
            matching: LogQuery(text: "BETA"),
            bucketCount: 3,
            slowThreshold: Constants.slowThreshold
        )
        let byDuration = try await storage.summary(
            matching: LogQuery(minDuration: 1),
            bucketCount: 3,
            slowThreshold: Constants.slowThreshold
        )
        let byDates = try await storage.summary(
            matching: LogQuery(
                since: baseDate.addingTimeInterval(1),
                until: baseDate.addingTimeInterval(3)
            ),
            bucketCount: 3,
            slowThreshold: Constants.slowThreshold
        )

        #expect(byText.total == 1)
        #expect(byText.levels == [.error: 1])
        #expect(byDuration.total == 1)
        #expect(byDuration.slow == 1)
        #expect(byDates.total == 2)
        #expect(byDates.categories == [.general: 1, .network: 1])
    }

    // MARK: - Подсчёт, удаление и хранение

    @Test(
        "Count returns the number of entries matching the filter",
        arguments: StorageKind.allCases
    )
    func countMatchesFilter(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        try await storage.append([
            Fixtures.entry(level: .error),
            Fixtures.entry(level: .info),
            Fixtures.entry(level: .error)
        ])

        let count = try await storage.count(matching: LogQuery(levels: [.error], limit: 1))

        #expect(count == 2)
    }

    @Test("Remove deletes only matching entries", arguments: StorageKind.allCases)
    func removeDeletesOnlyMatching(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let keep = Fixtures.entry(level: .info)
        try await storage.append([keep, Fixtures.entry(level: .error)])
        try await storage.remove(matching: LogQuery(levels: [.error]))

        let result = try await storage.entries(matching: LogQuery())

        #expect(ids(result) == [keep.id])
    }

    @Test("Retention max age drops older entries", arguments: StorageKind.allCases)
    func retentionMaxAgeDropsOlderEntries(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let maxAge = Constants.maxAge
        let now = Fixtures.Constants.baseDate.addingTimeInterval(Constants.now)
        let old = Fixtures.entry(date: now.addingTimeInterval(-(maxAge + 1)))
        let edge = Fixtures.entry(date: now.addingTimeInterval(-maxAge))
        let fresh = Fixtures.entry(date: now.addingTimeInterval(-1))
        try await storage.append([old, edge, fresh])
        try await storage.applyRetention(LogRetention(maxAge: .seconds(maxAge)), now: now)

        let result = try await storage.entries(matching: LogQuery())

        #expect(ids(result) == [fresh.id, edge.id])
    }
}

// MARK: - Вспомогательные методы

private extension StorageContract {
    /// Записи, из которых шесть с одной датой лежат на границе второй и третьей страницы
    static func entriesWithTiedDates() -> [LogEntry] {
        let tiedDate = Fixtures.Constants.baseDate.addingTimeInterval(Constants.tiedDateOffset)

        return (0..<Constants.tiedBoundaryTotal).map { index in
            let isTied = (Constants.tiedFirstIndex..<Constants.tiedEndIndex).contains(index)
            let date = Fixtures.Constants.baseDate.addingTimeInterval(Double(index))

            return Fixtures.entry(message: "\(index)", date: isTied ? tiedDate : date)
        }
    }

    /// Записи, у которых каждая следующая новее предыдущей на секунду
    static func entriesOneSecondApart(count: Int) -> [LogEntry] {
        return (0..<count).map { index in
            return Fixtures.entry(
                date: Fixtures.Constants.baseDate.addingTimeInterval(Double(index))
            )
        }
    }
}

// MARK: - Константы

private extension StorageContract {
    enum Constants {
        /// Размер страницы в тестах листания
        static let pageSize = 10

        /// Всего записей в тесте листания с фильтром, подходит каждая вторая
        static let filteredTotal = 12

        /// Размер страницы в тесте листания с фильтром
        static let filteredPageSize = 4

        /// Длина короткого периода в миллисекундах между первой и последней записью
        static let shortPeriodMilliseconds = 3

        /// Сколько записей листается в тесте со вставкой в начало
        static let pagedCount = 25

        /// Сколько записей добавляется в начало между страницами
        static let insertedCount = 5

        /// Всего записей в тесте с равными датами на границе страниц
        static let tiedBoundaryTotal = 25

        /// Смещение общей даты: между седьмой и восьмой записью с конца
        static let tiedDateOffset: TimeInterval = 17.5

        /// Индекс первой записи с общей датой
        static let tiedFirstIndex = 7

        /// Индекс, на котором общая дата кончается
        static let tiedEndIndex = 13

        /// Лимит записей в проверяемом хранилище
        static let storageLimit = 10_000

        /// Смещение текущего времени от даты записей по умолчанию в секундах
        static let now: TimeInterval = 1000

        /// Максимальный возраст записи в тесте чистки в секундах
        static let maxAge: TimeInterval = 60

        /// Допуск сравнения дат в секундах, у Date точность около микросекунды
        static let epsilon: TimeInterval = 1e-5

        /// Порог медленного запроса в секундах, запрос ровно в порог считается медленным
        static let slowThreshold: TimeInterval = 1

        /// Слово, по которому запись находится и затем удаляется
        static let removedWord = "zebrafish"
    }
}
