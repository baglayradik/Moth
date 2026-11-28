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
        .appending(path: UUID().uuidString, directoryHint: .isDirectory)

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

    @Test("Search matches metadata value", arguments: StorageKind.allCases)
    func searchMatchesMetadataValue(kind: StorageKind) async throws {
        let storage = try self.makeStorage(kind)
        let hit = Fixtures.entry(metadata: ["order": "A-1234"])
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
        try await storage.applyRetention(Moth.Retention(maxAge: maxAge), now: now)

        let result = try await storage.entries(matching: LogQuery())

        #expect(ids(result) == [fresh.id, edge.id])
    }
}

// MARK: - Вспомогательные методы

private extension StorageContract {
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
        /// Лимит записей в проверяемом хранилище
        static let storageLimit = 10_000

        /// Смещение текущего времени от даты записей по умолчанию в секундах
        static let now: TimeInterval = 1000

        /// Максимальный возраст записи в тесте чистки в секундах
        static let maxAge: TimeInterval = 60

        /// Слово, по которому запись находится и затем удаляется
        static let removedWord = "zebrafish"
    }
}
