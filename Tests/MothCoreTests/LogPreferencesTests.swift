import Foundation
import Testing
@testable import MothCore

/// Тесты лимитов хранения и часового пояса, выбранных на устройстве
final class LogPreferencesTests: Sendable {
    /// Имя набора UserDefaults, уникальное для каждого теста
    private let suite = "moth.tests.\(UUID())"

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: self.suite)
    }

    @Test("Nothing saved gives no retention and no time zone")
    func nothingSavedGivesDefaults() {
        let preferences = LogPreferences(suiteName: self.suite)

        #expect(preferences.retention == nil)
        #expect(preferences.timeZone == nil)
    }

    @Test("Saved retention and time zone survive a new instance, unlimited stays unlimited")
    func savedPreferencesSurviveNewInstance() throws {
        let first = LogPreferences(suiteName: self.suite)
        first.setRetention(LogRetention(maxAge: .seconds(Constants.day), maxSize: nil))
        first.setTimeZone(try #require(TimeZone(identifier: "Asia/Tokyo")))

        let second = LogPreferences(suiteName: self.suite)

        #expect(second.retention == LogRetention(maxAge: .seconds(Constants.day), maxSize: nil))
        #expect(second.timeZone?.identifier == "Asia/Tokyo")
    }

    @Test("Set retention removes entries over the new limit right away")
    func setRetentionRemovesOldEntries() async throws {
        let clock = FakeClock(start: Fixtures.Constants.baseDate)
        let moth = self.makeMoth(now: { return clock.now })
        moth.info(Constants.oldMessage)
        _ = try await moth.entries()

        clock.advance(by: Constants.day * 2)
        moth.info(Constants.newMessage)
        await moth.setRetention(LogRetention(maxAge: .seconds(Constants.day), maxSize: nil))

        let messages = try await moth.entries().map(\.message)

        #expect(messages == [Constants.newMessage])
        #expect(moth.retention == LogRetention(maxAge: .seconds(Constants.day), maxSize: nil))
    }

    @Test("New logger with the same settings starts with saved retention")
    func newLoggerStartsWithSavedRetention() async {
        let first = self.makeMoth(now: { return Date() })
        await first.setRetention(LogRetention(maxAge: nil, maxSize: .bytes(Constants.size)))

        let second = self.makeMoth(now: { return Date() })

        #expect(second.retention == LogRetention(maxAge: nil, maxSize: .bytes(Constants.size)))
    }

    @Test("Nothing saved gives configured retention and time zone")
    func nothingSavedGivesConfiguredRetention() throws {
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let moth = self.makeMoth(timeZone: tokyo, now: { return Date() })

        #expect(moth.retention == LogRetention.defaultLimits)
        #expect(moth.timeZone == tokyo)
    }

    @Test("Time zone chosen on the device wins over configured one")
    func chosenTimeZoneWinsOverConfigured() throws {
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let utc = try #require(TimeZone(identifier: "UTC"))
        self.makeMoth(timeZone: tokyo, now: { return Date() }).setTimeZone(utc)

        let reopened = self.makeMoth(timeZone: tokyo, now: { return Date() })

        #expect(reopened.timeZone.identifier == utc.identifier)
        #expect(reopened.configuredTimeZone == tokyo)
    }

    @Test("SQLite storage reports its size, in-memory storage does not")
    func storageSizeIsKnownOnlyForSQLite() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let sqlite = Moth(configuration: Moth.Configuration(
            storage: .sqlite(directory: directory),
            sinks: [],
            settingsSuiteName: self.suite
        ))
        _ = try await sqlite.entries()

        let size = try #require(await sqlite.storageSize())

        #expect(size > .zero)
        #expect(await self.makeMoth(now: { return Date() }).storageSize() == nil)
    }
}

// MARK: - Вспомогательные методы

private extension LogPreferencesTests {
    /// Создаёт логгер в памяти с отдельным набором настроек, часовым поясом и заданными часами
    func makeMoth(
        timeZone: TimeZone = TimeZone.current,
        now: @escaping @Sendable () -> Date
    ) -> Moth {
        let configuration = Moth.Configuration(
            storage: .inMemory(limit: Constants.storageLimit),
            sinks: [],
            settingsSuiteName: self.suite,
            timeZone: timeZone
        )

        return Moth(configuration: configuration, now: now)
    }
}

// MARK: - Константы

private extension LogPreferencesTests {
    enum Constants {
        /// Сутки в секундах
        static let day: TimeInterval = 86_400

        /// Лимит размера журнала в тестах
        static let size = 10 * 1024 * 1024

        /// Лимит записей в памяти
        static let storageLimit = 100

        /// Сообщение записи старше лимита
        static let oldMessage = "old"

        /// Сообщение свежей записи
        static let newMessage = "new"
    }
}
