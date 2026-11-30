import Foundation
import Testing
@testable import MothCore

final class SQLiteLogStorageTests: Sendable {
    /// Temporary database directory, removed after the test
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    deinit {
        try? FileManager.default.removeItem(at: self.directory)
    }

    // MARK: - Writing and reading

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

    // MARK: - Internal features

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
        // In PRAGMA table_info the column name is second and the primary key flag is sixth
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

    // MARK: - Export pages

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

        // First page boundary falls inside same-date entries, then the seq branch takes over
        #expect(first.next?.date == tiedDate.timeIntervalSince1970)
        #expect((first.entries + second.entries + third.entries) == old + tied)
        #expect(third.next == nil)
    }
}

// MARK: - Helpers

private extension SQLiteLogStorageTests {
    /// Database file URL in the temporary directory
    var databaseURL: URL {
        return self.directory.appendingPathComponent(SQLiteLogStorage.fileName)
    }
}

// MARK: - Constants

private extension SQLiteLogStorageTests {
    enum Constants {
        /// In-memory database URL whose path SQLite reads as :memory:
        static let inMemoryURL = URL(string: "file::memory:")!

        /// Database schema version the storage writes on creation
        static let schemaVersion: Int64 = 1

        /// Date offset of the second launch entries from the first in seconds
        static let launchGap: TimeInterval = 1

        /// Category of old entries deleted between pages
        static let oldCategory = LogCategory(rawValue: "old")

        /// Export page size in tests
        static let pageSize = 4

        /// Message used to search for the entry
        static let message = "payment"

        /// Message of the entry being read
        static let goodMessage = "good"

        /// Content that does not decode into an entry
        static let garbage = "garbage"

        /// Query that checks for the trigram tokenizer
        static let createTrigramTable =
            "CREATE VIRTUAL TABLE probe USING fts5(text, tokenize = 'trigram')"
    }
}
