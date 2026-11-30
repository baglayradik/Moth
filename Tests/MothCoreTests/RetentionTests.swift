import Foundation
import Testing
@testable import MothCore

final class RetentionTests: Sendable {
    /// Временный каталог базы, удаляется после теста
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    deinit {
        try? FileManager.default.removeItem(at: self.directory)
    }

    // MARK: - Размер

    @Test("Max size shrinks database below limit and keeps newest entries")
    func maxSizeShrinksDatabaseBelowLimit() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        let entries = RetentionTests.makeEntries()
        try await storage.append(entries)

        try await storage.applyRetention(
            LogRetention(maxSize: .bytes(Constants.maxSize)),
            now: Fixtures.Constants.baseDate
        )

        let remaining = try await storage.entries(matching: LogQuery(order: .oldestFirst))
        #expect(try self.databaseSize() <= Constants.maxSize)
        #expect(remaining.last == entries.last)
        #expect(remaining.contains(entries[.zero]) == false)
        #expect(remaining.isEmpty == false)
    }

    @Test("Small limit keeps newest entries instead of wiping history")
    func smallLimitKeepsNewestEntries() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        let entries = RetentionTests.makeEntries(count: Constants.smallEntryCount)
        try await storage.append(entries)
        let fullSize = try self.databaseSize()

        try await storage.applyRetention(
            LogRetention(maxSize: .bytes(fullSize / 2)),
            now: Fixtures.Constants.baseDate
        )

        let remaining = try await storage.entries(matching: LogQuery(order: .oldestFirst))
        #expect(try self.databaseSize() <= fullSize / 2)
        #expect(remaining.count > 1)
        #expect(remaining.count < Constants.smallEntryCount)
        #expect(remaining.last == entries.last)
    }

    @Test("Removed entries are also removed from text search")
    func removedEntriesAreRemovedFromSearch() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        try await storage.append(RetentionTests.makeEntries())

        try await storage.applyRetention(
            LogRetention(maxSize: .bytes(Constants.maxSize)),
            now: Fixtures.Constants.baseDate
        )

        #expect(try await storage.count(matching: LogQuery(text: Constants.firstMessage)) == .zero)
    }

    @Test("Max size not exceeded keeps everything")
    func maxSizeNotExceededKeepsEverything() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        try await storage.append([Fixtures.entry()])

        try await storage.applyRetention(
            LogRetention(maxSize: .bytes(Constants.hugeSize)),
            now: Fixtures.Constants.baseDate
        )

        #expect(try await storage.count(matching: LogQuery()) == 1)
    }

    @Test("Tiny max size empties storage without failing")
    func tinyMaxSizeEmptiesStorage() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        try await storage.append(RetentionTests.makeEntries())

        try await storage.applyRetention(
            LogRetention(maxSize: .bytes(1)),
            now: Fixtures.Constants.baseDate
        )

        #expect(try await storage.count(matching: LogQuery()) == .zero)
    }

    // MARK: - Без лимитов

    @Test("No limits keep everything")
    func noLimitsKeepEverything() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        try await storage.append(RetentionTests.makeEntries())

        try await storage.applyRetention(LogRetention(), now: Fixtures.Constants.baseDate)

        #expect(try await storage.count(matching: LogQuery()) == Constants.entryCount)
    }

    @Test("Non-positive max size keeps everything")
    func nonPositiveMaxSizeKeepsEverything() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        try await storage.append(RetentionTests.makeEntries())

        try await storage.applyRetention(
            LogRetention(maxSize: .bytes(.zero)),
            now: Fixtures.Constants.baseDate
        )

        #expect(try await storage.count(matching: LogQuery()) == Constants.entryCount)
    }

    @Test("Max age is applied together with max size")
    func maxAgeIsAppliedTogetherWithMaxSize() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        let entries = RetentionTests.makeEntries()
        try await storage.append(entries)
        let now = Fixtures.Constants.baseDate.addingTimeInterval(Constants.maxAge + 1)

        try await storage.applyRetention(
            LogRetention(maxAge: .seconds(Constants.maxAge), maxSize: .bytes(Constants.hugeSize)),
            now: now
        )

        #expect(try await storage.count(matching: LogQuery()) == Constants.entryCount - 1)
    }

    @Test("In-memory storage ignores max size")
    func inMemoryIgnoresMaxSize() async throws {
        let storage = InMemoryLogStorage(limit: Constants.entryCount)
        await storage.append(RetentionTests.makeEntries())

        await storage.applyRetention(
            LogRetention(maxSize: .bytes(1)),
            now: Fixtures.Constants.baseDate
        )

        #expect(await storage.count(matching: LogQuery()) == Constants.entryCount)
    }
}

// MARK: - Вспомогательные методы

private extension RetentionTests {
    /// Записи с большими сообщениями и возрастающими датами, самая старая первая
    static func makeEntries(count: Int = Constants.entryCount) -> [LogEntry] {
        let body = String(repeating: "x", count: Constants.messageLength)

        return (.zero..<count).map { index in
            return Fixtures.entry(
                message: index == .zero ? Constants.firstMessage + body : body,
                date: Fixtures.Constants.baseDate.addingTimeInterval(TimeInterval(index))
            )
        }
    }

    /// Размер базы по числу и размеру страниц
    func databaseSize() throws -> Int {
        let connection = try SQLiteConnection(
            url: self.directory.appendingPathComponent(SQLiteLogStorage.fileName)
        )
        let count = try connection.query("PRAGMA page_count", []) { row in
            return row.integer(.zero)
        }
        let size = try connection.query("PRAGMA page_size", []) { row in
            return row.integer(.zero)
        }

        return Int((count.first ?? .zero) * (size.first ?? .zero))
    }
}

// MARK: - Константы

private extension RetentionTests {
    enum Constants {
        /// Количество записей в тестовой базе
        static let entryCount = 300

        /// Количество записей в базе для проверки малого лимита
        static let smallEntryCount = 50

        /// Длина сообщения записи в символах
        static let messageLength = 1_500

        /// Лимит размера базы в байтах
        static let maxSize = 1_000_000

        /// Лимит, который тестовая база не превышает
        static let hugeSize = 100_000_000

        /// Максимальный возраст записей в секундах
        static let maxAge: TimeInterval = 100

        /// Уникальное начало сообщения самой старой записи
        static let firstMessage = "oldest-marker "
    }
}
