#if os(iOS)
import Foundation
import Testing
@testable import MothCore
@testable import MothUI

/// Settings model tests on in-memory storage
@MainActor
final class SettingsModelTests {
    /// UserDefaults suite name, unique per test
    private let suite = "\(Fixtures.Constants.suitePrefix)\(UUID())"

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: self.suite)
    }

    /// Toggle writes the value to logger settings and survives a new model
    @Test("Category output turned off → value saved and visible to a new model")
    func settingsToggleIsPersisted() {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = SettingsModel(store: moth)

        model.setEnabled(false, output: LogOutput.storage, for: LogCategory.push)

        let reopened = SettingsModel(store: Fixtures.makeMoth(suite: self.suite))
        #expect(model.isEnabled(LogOutput.storage, for: LogCategory.push) == false)
        #expect(reopened.isEnabled(LogOutput.storage, for: LogCategory.push) == false)
        #expect(reopened.isEnabled(LogOutput.storage, for: LogCategory.network))
    }

    /// Clearing a category leaves entries of other categories intact
    @Test("Clearing a category → only its entries removed")
    func clearCategoryRemovesOnlyItsEntries() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = SettingsModel(store: moth)
        moth.info("a", category: LogCategory.push)
        moth.info("b", category: LogCategory.push)
        moth.info("c", category: LogCategory.network)

        try await model.clear(category: LogCategory.push)

        let pushCount = try await moth.count(matching: LogQuery(categories: [LogCategory.push]))
        let networkCount = try await moth.count(
            matching: LogQuery(categories: [LogCategory.network])
        )
        #expect(pushCount == 0)
        #expect(networkCount == 1)
    }

    /// Loading counts entries per category, clearing resets its own counter
    @Test("Entries in two categories → per-category counters, push is zero after clearing")
    func reloadCountsEntriesPerCategory() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = SettingsModel(store: moth)
        moth.info("a", category: LogCategory.push)
        moth.info("b", category: LogCategory.push)
        moth.info("c", category: LogCategory.network)

        #expect(model.counts.isEmpty)

        try await model.reload()

        #expect(model.counts[LogCategory.push] == 2)
        #expect(model.counts[LogCategory.network] == 1)
        #expect(model.counts[LogCategory.analytics] == 0)

        try await model.clear(category: LogCategory.push)

        #expect(model.counts[LogCategory.push] == 0)
        #expect(model.counts[LogCategory.network] == 1)
    }

    /// Card title declines the entry count, before loading only the category name
    @Test("842, 1, 5 and no counter → Russian plural forms of entries, English form, name only")
    func titleUsesPluralForms() {
        let russian = Locale(identifier: "ru_RU")
        let network = LogCategory.network

        #expect(
            SettingsModel.title(for: network, count: 842, locale: russian)
                == "network · 842\u{00A0}записи"
        )
        #expect(
            SettingsModel.title(for: network, count: 1, locale: russian)
                == "network · 1\u{00A0}запись"
        )
        #expect(
            SettingsModel.title(for: network, count: 5, locale: russian)
                == "network · 5\u{00A0}записей"
        )
        #expect(
            SettingsModel.title(for: network, count: 1, locale: Locale(identifier: "en_US"))
                == "network · 1\u{00A0}entry"
        )
        #expect(SettingsModel.title(for: network, count: nil, locale: russian) == "network")
    }

    // MARK: - Storage

    /// Configured age outside the presets is inserted into the list in order
    @Test("Age 12 hours → 12 h, 1, 3, 7, 30 days, no limit")
    func ageOptionsIncludeConfiguredValue() {
        let day: TimeInterval = 86_400
        let options = SettingsModel.ageOptions(including: day / 2)

        #expect(options == [day / 2, day, 3 * day, 7 * day, 30 * day, nil])
        #expect(SettingsModel.ageOptions(including: 7 * day).count == 5)
    }

    /// "No limit" size is offered only when already selected
    @Test("Size 50 MB → four options, no limit → a fifth unlimited option")
    func sizeOptionsOfferUnlimitedOnlyWhenCurrent() {
        let megabyte = 1024 * 1024

        #expect(
            SettingsModel.sizeOptions(including: 50 * megabyte)
                == [10 * megabyte, 50 * megabyte, 100 * megabyte, 250 * megabyte]
        )
        #expect(SettingsModel.sizeOptions(including: nil).last == Optional<Int>.none)
        #expect(SettingsModel.sizeOptions(including: nil).count == 5)
    }

    /// Limit and used space labels in Russian
    @Test("7 days, 50 MB, no limit, 1.5 MB of 50 MB → texts in Russian")
    func storageTextsAreLocalized() {
        let russian = Locale(identifier: "ru_RU")
        let megabyte = 1024 * 1024

        #expect(SettingsModel.ageText(7 * 86_400, locale: russian) == "7 дней")
        #expect(SettingsModel.ageText(nil, locale: russian) == "Без ограничения")
        #expect(SettingsModel.sizeText(50 * megabyte, locale: russian) == "50\u{00A0}МБ")
        #expect(
            SettingsModel.usedText(megabyte * 3 / 2, limit: 50 * megabyte, locale: russian)
                == "Занято 1,5\u{00A0}МБ из 50\u{00A0}МБ"
        )
        #expect(
            SettingsModel.usedText(megabyte * 3 / 2, limit: nil, locale: russian)
                == "Занято 1,5\u{00A0}МБ"
        )
    }

    /// Configured time zone first, then system and UTC, duplicates removed
    @Test("Moscow in config, system Tokyo, UTC selected → Moscow, Tokyo, UTC without repeats")
    func timeZoneOptionsAreUnique() throws {
        let moscow = try #require(TimeZone(identifier: "Europe/Moscow"))
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let utc = try #require(TimeZone(secondsFromGMT: .zero))
        let options = SettingsModel.timeZoneOptions(
            configured: moscow,
            selected: utc,
            system: tokyo
        )

        #expect(options == ["Europe/Moscow", "Asia/Tokyo", utc.identifier])
        #expect(
            SettingsModel.timeZoneOptions(configured: tokyo, selected: utc, system: tokyo)
                == ["Asia/Tokyo", utc.identifier]
        )
    }

    /// System UTC zone is not repeated as a separate menu item
    @Test("System zone UTC → Moscow and a single UTC item")
    func systemUTCIsListedOnce() throws {
        let moscow = try #require(TimeZone(identifier: "Europe/Moscow"))
        let utc = try #require(TimeZone(secondsFromGMT: .zero))

        #expect(
            SettingsModel.timeZoneOptions(configured: moscow, selected: utc, system: utc)
                == ["Europe/Moscow", utc.identifier]
        )
    }

    /// System and UTC are labeled in words, others by identifier
    @Test("System Tokyo, GMT, Europe/Moscow → titles System, UTC, Europe/Moscow")
    func timeZoneTitlesAreReadable() throws {
        let russian = Locale(identifier: "ru_RU")
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let utc = try #require(TimeZone(secondsFromGMT: .zero))

        #expect(
            SettingsModel.timeZoneTitle("Asia/Tokyo", locale: russian, system: tokyo) == "Системный"
        )
        #expect(
            SettingsModel.timeZoneTitle(utc.identifier, locale: russian, system: tokyo) == "UTC"
        )
        #expect(
            SettingsModel.timeZoneTitle("Europe/Moscow", locale: russian, system: tokyo)
                == "Europe/Moscow"
        )
    }

    /// System UTC zone is labeled as system
    @Test("System zone UTC → UTC item labeled System")
    func systemUTCIsTitledSystem() throws {
        let russian = Locale(identifier: "ru_RU")
        let utc = try #require(TimeZone(secondsFromGMT: .zero))

        #expect(
            SettingsModel.timeZoneTitle(utc.identifier, locale: russian, system: utc) == "Системный"
        )
    }

    /// New limit is saved immediately and reaches the model
    @Test("Age 1 day selected → limit in the model and in a new model of the same suite")
    func maxAgeIsSavedAndApplied() async throws {
        let model = SettingsModel(store: Fixtures.makeMoth(suite: self.suite))

        try await model.setMaxAge(86_400)

        let reopened = SettingsModel(store: Fixtures.makeMoth(suite: self.suite))
        #expect(model.retention.maxAge?.seconds == 86_400)
        #expect(reopened.retention.maxAge?.seconds == 86_400)
    }
}
#endif
