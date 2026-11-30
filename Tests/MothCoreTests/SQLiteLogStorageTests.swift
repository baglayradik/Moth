import Foundation
import Testing
@testable import MothCore

final class SQLiteLogStorageTests: Sendable {
    /// Временный каталог базы, удаляется после теста
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    deinit {
        try? FileManager.default.removeItem(at: self.directory)
    }

    // MARK: - Запись и чтение

    @Test("Entries of two launches survive reopening in stable order")
    func entriesSurviveReopening() async throws {
        let firstLaunch = UUID()
        let secondLaunch = UUID()
        let laterDate = Fixtures.Constants.baseDate.addingTimeInterval(Constants.launchGap)
        let written = [
            Fixtures.entry(message: "a", launchID: firstLaunch),
            Fixtures.entry(message: "b", launchID: firstLaunch),
            Fixtures.entry(message: "c", date: laterDate, launchID: secondLaunch),
            Fixtures.entry(message: "d", date: laterDate, launchID: secondLaunch)
        ]
        try await SQLiteLogStorage(directory: self.directory).append(written)

        let reopened = SQLiteLogStorage(directory: self.directory)

        #expect(try await reopened.entries(matching: LogQuery(order: .oldestFirst)) == written)
        #expect(
            try await reopened.entries(matching: LogQuery(order: .newestFirst))
                == written.reversed()
        )
        #expect(try await reopened.count(matching: LogQuery(launchID: secondLaunch)) == 2)
    }

    @Test("Duplicate ID is ignored")
    func duplicateIDIsIgnored() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        let entry = Fixtures.entry(message: Constants.message)

        try await storage.append([entry, entry])
        try await storage.append([entry])

        #expect(try await storage.count(matching: LogQuery()) == 1)
        #expect(try await storage.count(matching: LogQuery(text: Constants.message)) == 1)
    }

    // MARK: - Служебные возможности

    @Test("Schema version is set")
    func schemaVersionIsSet() async throws {
        _ = try await SQLiteLogStorage(directory: self.directory).count(matching: LogQuery())

        let connection = try SQLiteConnection(url: self.databaseURL)
        let versions = try connection.query("PRAGMA user_version", []) { row in
            return row.integer(.zero)
        }

        #expect(versions == [Constants.schemaVersion])
    }

    @Test("Entries have an explicit integer primary key")
    func entriesHaveExplicitIntegerPrimaryKey() async throws {
        _ = try await SQLiteLogStorage(directory: self.directory).count(matching: LogQuery())

        let connection = try SQLiteConnection(url: self.databaseURL)
        // В PRAGMA table_info имя столбца второе, признак первичного ключа шестой
        let keys = try connection.query("PRAGMA table_info(entries)", []) { row in
            return (name: row.text(1), type: row.text(2), isKey: row.integer(5) == 1)
        }

        let key = try #require(keys.first { column in return column.isKey })
        #expect(key.name == "seq")
        #expect(key.type == "INTEGER")
    }

    @Test("Directory is excluded from backup")
    func directoryIsExcludedFromBackup() async throws {
        _ = try await SQLiteLogStorage(directory: self.directory).count(matching: LogQuery())

        let values = try self.directory.resourceValues(forKeys: [.isExcludedFromBackupKey])

        #expect(values.isExcludedFromBackup == true)
    }

    @Test("Undecodable row is skipped")
    func undecodableRowIsSkipped() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        let good = Fixtures.entry(message: Constants.goodMessage)
        try await storage.append([good])

        let connection = try SQLiteConnection(url: self.databaseURL)
        try connection.run(
            "INSERT INTO entries (id, date, launch_id, level, category, payload) "
                + "VALUES (?, ?, ?, ?, ?, ?)",
            [
                .text(UUID().uuidString),
                .real(Fixtures.Constants.baseTimestamp),
                .text(Fixtures.Constants.launchID.uuidString),
                .integer(Int64(LogLevel.info.ordinal)),
                .text(LogCategory.general.rawValue),
                .blob(Data(Constants.garbage.utf8))
            ]
        )

        #expect(try await storage.entries(matching: LogQuery()) == [good])
    }

    @Test("FTS5 trigram tokenizer is available")
    func fts5TrigramIsAvailable() throws {
        let connection = try SQLiteConnection(url: Constants.inMemoryURL)

        try connection.execute(Constants.createTrigramTable)
    }

    // MARK: - Страницы выгрузки

    @Test("Export pages join without gaps or duplicates after the oldest rows are deleted")
    func exportPagesJoinAfterOldestRowsAreDeleted() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        let tiedDate = Fixtures.Constants.baseDate.addingTimeInterval(Constants.launchGap)
        let old = (0..<2).map { _ in return Fixtures.entry(category: Constants.oldCategory) }
        let tied = (0..<8).map { index in
            return Fixtures.entry(message: "\(index)", date: tiedDate)
        }
        try await storage.append(old + tied)

        let first = try await storage.page(
            matching: LogQuery(order: .oldestFirst),
            after: nil,
            limit: Constants.pageSize
        )
        try await storage.remove(matching: LogQuery(categories: [Constants.oldCategory]))
        let second = try await storage.page(
            matching: LogQuery(order: .oldestFirst),
            after: first.next,
            limit: Constants.pageSize
        )
        let third = try await storage.page(
            matching: LogQuery(order: .oldestFirst),
            after: second.next,
            limit: Constants.pageSize
        )

        // Граница первой страницы лежит внутри записей с одной датой, дальше работает ветка seq
        #expect(first.next?.date == tiedDate.timeIntervalSince1970)
        #expect((first.entries + second.entries + third.entries) == old + tied)
        #expect(third.next == nil)
    }
}

// MARK: - Вспомогательные методы

private extension SQLiteLogStorageTests {
    /// Адрес файла базы во временном каталоге
    var databaseURL: URL {
        return self.directory.appendingPathComponent(SQLiteLogStorage.fileName)
    }
}

// MARK: - Константы

private extension SQLiteLogStorageTests {
    enum Constants {
        /// Адрес базы в памяти, путь которого SQLite понимает как :memory:
        static let inMemoryURL = URL(string: "file::memory:")!

        /// Версия схемы базы, которую хранилище записывает при создании
        static let schemaVersion: Int64 = 1

        /// Сдвиг даты записей второго запуска относительно первого в секундах
        static let launchGap: TimeInterval = 1

        /// Категория старых записей, которые удаляются между страницами
        static let oldCategory = LogCategory(rawValue: "old")

        /// Размер страницы выгрузки в тестах
        static let pageSize = 4

        /// Сообщение, по которому ищется запись
        static let message = "payment"

        /// Сообщение читаемой записи
        static let goodMessage = "good"

        /// Содержимое, которое не декодируется в запись
        static let garbage = "garbage"

        /// Запрос, который проверяет наличие токенайзера trigram
        static let createTrigramTable =
            "CREATE VIRTUAL TABLE probe USING fts5(text, tokenize = 'trigram')"
    }
}
