import Foundation
import SQLite3
import Testing
#if canImport(UIKit)
import UIKit
#endif
@testable import MothCore

final class SQLiteRecoveryTests: Sendable {
    /// Temporary database directory, removed after the test
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    deinit {
        try? FileManager.default.removeItem(at: self.directory)
    }

    // MARK: - Unavailable database

    @Test("Entries are buffered while database cannot open")
    func entriesAreBufferedWhileDatabaseCannotOpen() async throws {
        try self.blockDirectory()
        let storage = SQLiteLogStorage(directory: self.directory)
        let entry = Fixtures.entry(message: Constants.message)

        try await storage.append([entry])

        #expect(try await storage.entries(matching: LogQuery()) == [entry])
        #expect(try await storage.count(matching: LogQuery()) == 1)
    }

    @Test("Pages while database cannot open go through the whole buffer in order")
    func pagesWhileDatabaseCannotOpenGoThroughBuffer() async throws {
        try self.blockDirectory()
        let storage = SQLiteLogStorage(directory: self.directory)
        let entries = self.datedEntries()
        try await storage.append(entries)
        let query = LogQuery(order: .newestFirst)

        let first = try await storage.page(matching: query, after: nil, limit: 2)
        let second = try await storage.page(
            matching: query,
            after: try #require(first.next),
            limit: 2
        )

        #expect(first.entries == [entries[2], entries[1]])
        #expect(second.entries == [entries[0]])
        #expect(second.next == nil)
    }

    @Test("Buffer export ends when database opens between pages")
    func bufferExportEndsWhenDatabaseOpensBetweenPages() async throws {
        try self.blockDirectory()
        let storage = SQLiteLogStorage(directory: self.directory)
        try await storage.append(self.datedEntries())
        let query = LogQuery(order: .newestFirst)
        let first = try await storage.page(matching: query, after: nil, limit: 2)

        try FileManager.default.removeItem(at: self.directory)
        await storage.reopenIfNeeded()
        let second = try await storage.page(
            matching: query,
            after: try #require(first.next),
            limit: 2
        )

        // Buffer cursor does not fit the database, insertion numbers differ there
        #expect(second.entries.isEmpty)
        #expect(second.next == nil)
    }

    @Test("Database export ends when database becomes unavailable between pages")
    func databaseExportEndsWhenDatabaseBecomesUnavailable() async throws {
        let storage = SQLiteLogStorage(directory: self.directory)
        try await storage.append(self.datedEntries())
        let query = LogQuery(order: .newestFirst)
        let first = try await storage.page(matching: query, after: nil, limit: 2)

        _ = await storage.runCorruptingAction(failures: Int.max)
        try await storage.append([Fixtures.entry(message: Constants.message)])
        let second = try await storage.page(
            matching: query,
            after: try #require(first.next),
            limit: 2
        )

        // Database cursor does not fit the buffer, insertion numbers differ there
        #expect(second.entries.isEmpty)
        #expect(second.next == nil)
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

    @Test("Reopen right after a failed write ignores the retry pause and flushes the buffer")
    func bufferIsFlushedAfterReopen() async throws {
        try self.blockDirectory()
        // Clock is stopped, so the write retry pause has not passed yet
        let clock = StubClock(start: Fixtures.Constants.baseDate)
        let storage = SQLiteLogStorage(directory: self.directory, now: { return clock.now })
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

    #if canImport(UIKit)
    @Test("Protected data notification reopens the database and flushes the buffer")
    func protectedDataNotificationReopens() async throws {
        try self.blockDirectory()
        // Own notification center so storages of parallel tests are not reopened
        let center = NotificationCenter()
        let storage = SQLiteLogStorage(directory: self.directory, notificationCenter: center)
        let entry = Fixtures.entry(message: Constants.message)
        try await storage.append([entry])
        try FileManager.default.removeItem(at: self.directory)

        center.post(
            name: UIApplication.protectedDataDidBecomeAvailableNotification,
            object: nil
        )

        // Polls the storage itself: the second instance could fail on a schema migration race
        for _ in 0..<Constants.reopenPollAttempts where await storage.isConnectionOpen == false {
            try await Task.sleep(nanoseconds: Constants.reopenPollNanoseconds)
        }
        // Connection opens and the buffer flushes in a single actor call
        #expect(await storage.isConnectionOpen)
        #expect(await storage.pending.isEmpty)
        #expect(try await storage.entries(matching: LogQuery()) == [entry])
    }
    #endif

    @Test("Retry happens only after interval")
    func retryHappensAfterInterval() async throws {
        try self.blockDirectory()
        let clock = StubClock(start: Fixtures.Constants.baseDate)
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

    @Test("Backward clock jump still retries opening on write")
    func backwardClockJumpStillRetries() async throws {
        try self.blockDirectory()
        let clock = StubClock(start: Fixtures.Constants.baseDate)
        let storage = SQLiteLogStorage(directory: self.directory, now: { return clock.now })
        let first = Fixtures.entry(message: Constants.message)
        let second = Fixtures.entry(message: Constants.laterMessage)
        try await storage.append([first])
        try FileManager.default.removeItem(at: self.directory)

        clock.advance(by: -Constants.backwardJump)
        try await storage.append([second])

        let reopened = SQLiteLogStorage(directory: self.directory)
        let stored = try await reopened.entries(matching: LogQuery(order: .oldestFirst))
        #expect(stored == [first, second])
    }

    // MARK: - Write error

    @Test("Disk full retries with pause")
    func diskFullRetriesWithPause() async throws {
        let clock = StubClock(start: Fixtures.Constants.baseDate)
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

    // MARK: - Corrupted database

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

// MARK: - Helpers

private extension SQLiteRecoveryTests {
    /// Database file URL in the temporary directory
    var databaseURL: URL {
        return self.directory.appendingPathComponent(SQLiteLogStorage.fileName)
    }

    /// Database file path in the temporary directory
    var databasePath: String {
        return self.databaseURL.path
    }

    /// Path where the corrupted database is set aside
    var corruptedPath: String {
        return self.directory
            .appendingPathComponent(SQLiteLogStorage.corruptedFileName)
            .path
    }

    /// Three entries with dates ascending one second apart
    func datedEntries() -> [LogEntry] {
        return (0..<Constants.datedEntryCount).map { index in
            return Fixtures.entry(
                message: "\(index)",
                date: Fixtures.Constants.baseDate.addingTimeInterval(Double(index))
            )
        }
    }

    /// Puts a regular file in place of the directory so the database fails to open
    func blockDirectory() throws {
        try Data(Constants.garbage.utf8).write(to: self.directory)
    }

    /// Number of entries in the database file via a separate connection
    func storedCount() throws -> Int64 {
        let connection = try SQLiteConnection(url: self.databaseURL)
        let counts = try connection.query("SELECT COUNT(*) FROM entries", []) { row in
            return row.integer(.zero)
        }

        return counts.first ?? .zero
    }
}

// MARK: - Corrupting action

private extension SQLiteLogStorage {
    /// Runs a database action that throws corruption the first failures times and counts runs
    func runCorruptingAction(failures: Int) -> (runs: Int, succeeded: Bool) {
        var runs = Int.zero

        do {
            try self.withDatabase(SQLiteLogStorage.Access.read) { _ in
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

    /// Whether the database connection is open
    var isConnectionOpen: Bool {
        return self.connection != nil
    }

    /// Stops the database from growing past its current size so writes fail with SQLITE_FULL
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

// MARK: - Constants

private extension SQLiteRecoveryTests {
    enum Constants {
        /// First entry message
        static let message = "first"

        /// Number of entries with different dates for paged reading
        static let datedEntryCount = 3

        /// Reopen wait attempts after a notification, with headroom up to 10 s under load
        static let reopenPollAttempts = 200

        /// Pause between reopen checks, 50 ms
        static let reopenPollNanoseconds: UInt64 = 50_000_000

        /// Second entry message
        static let laterMessage = "second"

        /// Third entry message
        static let lastMessage = "third"

        /// Clock step to the retry interval boundary in seconds
        static let step: TimeInterval = 1

        /// How far the clock is set back in seconds
        static let backwardJump: TimeInterval = 60

        /// Text of the corruption error thrown by the test action
        static let corruptMessage = "database disk image is malformed"

        /// Length of a message that needs new database pages
        static let bigMessageLength = 200_000

        /// Default maximum SQLite database page count
        static let maxPageCount: Int64 = 4_294_967_294

        /// Content that is not an SQLite database
        static let garbage = String(repeating: "garbage ", count: 512)
    }
}
