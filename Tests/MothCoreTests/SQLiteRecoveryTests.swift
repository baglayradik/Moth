import Foundation
import SQLite3
import Testing
@testable import MothCore

final class SQLiteRecoveryTests: Sendable {
    /// Временный каталог базы, удаляется после теста
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    deinit {
        try? FileManager.default.removeItem(at: self.directory)
    }

    // MARK: - Недоступная база

    @Test("Entries are buffered while database cannot open")
    func entriesAreBufferedWhileDatabaseCannotOpen() async throws {
        try self.blockDirectory()
        let storage = SQLiteLogStorage(directory: self.directory)
        let entry = Fixtures.entry(message: Constants.message)

        try await storage.append([entry])

        #expect(try await storage.entries(matching: LogQuery()) == [entry])
        #expect(try await storage.count(matching: LogQuery()) == 1)
    }

    @Test("Page while database cannot open keeps the order and limit from the buffer")
    func pageWhileDatabaseCannotOpenKeepsOrderAndLimit() async throws {
        try self.blockDirectory()
        let storage = SQLiteLogStorage(directory: self.directory)
        let entries = (0..<3).map { index in
            return Fixtures.entry(
                message: "\(index)",
                date: Fixtures.Constants.baseDate.addingTimeInterval(Double(index))
            )
        }
        try await storage.append(entries)

        let page = try await storage.page(
            matching: LogQuery(order: .newestFirst),
            after: nil,
            limit: 2
        )

        #expect(page.entries == [entries[2], entries[1]])
        #expect(page.next == nil)
    }

    @Test("Removing while database cannot open removes from buffer")
    func removingWhileDatabaseCannotOpenRemovesFromBuffer() async throws {
        try self.blockDirectory()
        let storage = SQLiteLogStorage(directory: self.directory)
        let kept = Fixtures.entry(level: .info)
        try await storage.append([kept, Fixtures.entry(level: .error)])

        try await storage.remove(matching: LogQuery(levels: [.warning, .error]))

        #expect(try await storage.entries(matching: LogQuery()) == [kept])
    }

    @Test("Buffer is flushed after reopen")
    func bufferIsFlushedAfterReopen() async throws {
        try self.blockDirectory()
        let storage = SQLiteLogStorage(directory: self.directory)
        let entries = [
            Fixtures.entry(message: Constants.message),
            Fixtures.entry(message: Constants.laterMessage)
        ]
        try await storage.append(entries)

        try FileManager.default.removeItem(at: self.directory)
        await storage.reopenIfNeeded()

        let reopened = SQLiteLogStorage(directory: self.directory)
        #expect(try await reopened.entries(matching: LogQuery(order: .oldestFirst)) == entries)
    }

    @Test("Retry happens only after interval")
    func retryHappensAfterInterval() async throws {
        try self.blockDirectory()
        let clock = FakeClock(start: Fixtures.Constants.baseDate)
        let storage = SQLiteLogStorage(directory: self.directory, now: { return clock.now })
        let first = Fixtures.entry(message: Constants.message)
        let second = Fixtures.entry(message: Constants.laterMessage)
        let third = Fixtures.entry(message: Constants.lastMessage)
        try await storage.append([first])
        try FileManager.default.removeItem(at: self.directory)

        clock.advance(by: SQLiteLogStorage.retryInterval - Constants.step)
        try await storage.append([second])
        #expect(FileManager.default.fileExists(atPath: self.databasePath) == false)

        clock.advance(by: Constants.step)
        try await storage.append([third])

        let reopened = SQLiteLogStorage(directory: self.directory)
        let stored = try await reopened.entries(matching: LogQuery(order: .oldestFirst))
        #expect(stored == [first, second, third])
    }

    @Test("Reading while database cannot open does not retry opening")
    func readingWhileDatabaseCannotOpenDoesNotRetry() async throws {
        try self.blockDirectory()
        let storage = SQLiteLogStorage(directory: self.directory)
        try await storage.append([Fixtures.entry()])
        try FileManager.default.removeItem(at: self.directory)

        _ = try await storage.entries(matching: LogQuery())
        _ = try await storage.count(matching: LogQuery())

        #expect(FileManager.default.fileExists(atPath: self.databasePath) == false)
    }

    @Test("Buffer evicts oldest entries beyond limit")
    func bufferEvictsOldestBeyondLimit() async throws {
        try self.blockDirectory()
        let storage = SQLiteLogStorage(directory: self.directory)
        let entries = (.zero...SQLiteLogStorage.pendingLimit).map { index in
            return Fixtures.entry(message: String(index))
        }

        try await storage.append(entries)

        let buffered = try await storage.entries(matching: LogQuery(order: .oldestFirst))
        #expect(buffered == Array(entries.dropFirst()))
    }

    @Test("Backward clock jump still retries opening")
    func backwardClockJumpStillRetries() async throws {
        try self.blockDirectory()
        let clock = FakeClock(start: Fixtures.Constants.baseDate)
        let storage = SQLiteLogStorage(directory: self.directory, now: { return clock.now })
        let entry = Fixtures.entry(message: Constants.message)
        try await storage.append([entry])
        try FileManager.default.removeItem(at: self.directory)

        clock.advance(by: -Constants.backwardJump)
        await storage.reopenIfNeeded()

        let reopened = SQLiteLogStorage(directory: self.directory)
        #expect(try await reopened.entries(matching: LogQuery()) == [entry])
    }

    // MARK: - Ошибка записи

    @Test("Disk full retries with pause")
    func diskFullRetriesWithPause() async throws {
        let clock = FakeClock(start: Fixtures.Constants.baseDate)
        let storage = SQLiteLogStorage(directory: self.directory, now: { return clock.now })
        let body = String(repeating: "x", count: Constants.bigMessageLength)
        let first = Fixtures.entry(message: Constants.message)
        try await storage.append([first])
        try await storage.limitDatabaseToCurrentSize(true)

        try await storage.append([Fixtures.entry(message: body)])
        try await storage.limitDatabaseToCurrentSize(false)
        clock.advance(by: SQLiteLogStorage.retryInterval - Constants.step)
        try await storage.append([Fixtures.entry(message: Constants.laterMessage)])

        #expect(try self.storedCount() == 1)

        clock.advance(by: Constants.step)
        try await storage.append([Fixtures.entry(message: Constants.lastMessage)])

        #expect(try self.storedCount() == 4)
    }

    // MARK: - Повреждённая база

    @Test("Corrupted database is set aside and recreated")
    func corruptedDatabaseIsSetAsideAndRecreated() async throws {
        try FileManager.default.createDirectory(
            at: self.directory,
            withIntermediateDirectories: true
        )
        try Data(Constants.garbage.utf8).write(to: self.databaseURL)
        let storage = SQLiteLogStorage(directory: self.directory)
        let entry = Fixtures.entry(message: Constants.message)

        try await storage.append([entry])

        #expect(FileManager.default.fileExists(atPath: self.corruptedPath))
        #expect(try await storage.entries(matching: LogQuery()) == [entry])

        let reopened = SQLiteLogStorage(directory: self.directory)
        #expect(try await reopened.entries(matching: LogQuery()) == [entry])
    }

    @Test("Clear without filters removes set-aside corrupted database")
    func clearWithoutFiltersRemovesCorruptedDatabase() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        _ = try await storage.count(matching: LogQuery())
        try Data(Constants.garbage.utf8).write(to: URL(fileURLWithPath: self.corruptedPath))

        try await storage.remove(matching: LogQuery(categories: [.network]))
        #expect(FileManager.default.fileExists(atPath: self.corruptedPath))

        try await storage.remove(matching: LogQuery())
        #expect(FileManager.default.fileExists(atPath: self.corruptedPath) == false)
    }

    @Test("Corruption on first run is recovered by one retry")
    func corruptionOnFirstRunIsRecoveredByOneRetry() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)

        let run = await storage.runCorruptingAction(failures: 1)

        #expect(run.runs == 2)
        #expect(run.succeeded)
        #expect(FileManager.default.fileExists(atPath: self.corruptedPath))
    }

    @Test("Repeated corruption falls back to buffer without looping")
    func repeatedCorruptionFallsBackToBufferWithoutLooping() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        let entry = Fixtures.entry(message: Constants.message)

        let run = await storage.runCorruptingAction(failures: Int.max)
        try await storage.append([entry])

        #expect(run.runs == 2)
        #expect(run.succeeded == false)
        #expect(await storage.isConnectionOpen == false)
        #expect(try await storage.entries(matching: LogQuery()) == [entry])
    }
}

// MARK: - Вспомогательные методы

private extension SQLiteRecoveryTests {
    /// Адрес файла базы во временном каталоге
    var databaseURL: URL {
        return self.directory.appendingPathComponent(SQLiteLogStorage.fileName)
    }

    /// Путь файла базы во временном каталоге
    var databasePath: String {
        return self.databaseURL.path
    }

    /// Путь, по которому откладывается повреждённая база
    var corruptedPath: String {
        return self.directory
            .appendingPathComponent(SQLiteLogStorage.corruptedFileName)
            .path
    }

    /// Кладёт обычный файл на место каталога, из-за чего база не открывается
    func blockDirectory() throws {
        try Data(Constants.garbage.utf8).write(to: self.directory)
    }

    /// Число записей в файле базы через отдельное соединение
    func storedCount() throws -> Int64 {
        let connection = try SQLiteConnection(url: self.databaseURL)
        let counts = try connection.query("SELECT COUNT(*) FROM entries", []) { row in
            return row.integer(.zero)
        }

        return counts.first ?? .zero
    }
}

// MARK: - Действие с порчей

private extension SQLiteLogStorage {
    /// Запускает действие с базой, которое бросает порчу первые failures раз, и считает запуски
    func runCorruptingAction(failures: Int) -> (runs: Int, succeeded: Bool) {
        var runs = Int.zero

        do {
            try self.withDatabase(retryingOpenAfter: nil) { _ in
                runs += 1

                guard runs > failures else {
                    throw SQLiteError(
                        code: SQLITE_CORRUPT,
                        message: SQLiteRecoveryTests.Constants.corruptMessage
                    )
                }
            }
        } catch {
            return (runs: runs, succeeded: false)
        }

        return (runs: runs, succeeded: true)
    }

    /// Признак открытого соединения с базой
    var isConnectionOpen: Bool {
        return self.connection != nil
    }

    /// Запрещает базе расти дальше текущего размера, из-за чего запись падает с SQLITE_FULL
    func limitDatabaseToCurrentSize(_ isLimited: Bool) throws {
        guard let connection = self.connection else {
            throw SQLiteLogStorage.UnavailableError()
        }

        let pages = try connection.query("PRAGMA page_count", []) { row in
            return row.integer(.zero)
        }
        let limit = isLimited ? pages.first ?? .zero : SQLiteRecoveryTests.Constants.maxPageCount

        _ = try connection.query("PRAGMA max_page_count = \(limit)", []) { row in
            return row.integer(.zero)
        }
    }
}

// MARK: - Константы

private extension SQLiteRecoveryTests {
    enum Constants {
        /// Сообщение первой записи
        static let message = "first"

        /// Сообщение второй записи
        static let laterMessage = "second"

        /// Сообщение третьей записи
        static let lastMessage = "third"

        /// Шаг часов до границы интервала повторной попытки в секундах
        static let step: TimeInterval = 1

        /// Насколько часы переводятся назад в секундах
        static let backwardJump: TimeInterval = 60

        /// Текст ошибки порчи, которую бросает тестовое действие
        static let corruptMessage = "database disk image is malformed"

        /// Длина сообщения, которому нужны новые страницы базы
        static let bigMessageLength = 200_000

        /// Наибольшее число страниц базы SQLite по умолчанию
        static let maxPageCount: Int64 = 4_294_967_294

        /// Содержимое, которое не является базой SQLite
        static let garbage = String(repeating: "garbage ", count: 512)
    }
}
