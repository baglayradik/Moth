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
    @Test("Вывод категории выключен → значение сохранено и видно новой модели")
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
    @Test("Очистка категории → удалены только её записи")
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
    @Test("Записи двух категорий → счётчики по категориям, после очистки push – ноль")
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
    @Test("842, 1, 5 и нет счётчика → «network · 842 записи», «1 запись», «5 записей», имя")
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
    @Test("Возраст 12 часов → 12 ч, 1, 3, 7, 30 дней, без ограничения")
    func ageOptionsIncludeConfiguredValue() {
        let day: TimeInterval = 86_400
        let options = SettingsModel.ageOptions(including: day / 2)

        #expect(options == [day / 2, day, 3 * day, 7 * day, 30 * day, nil])
        #expect(SettingsModel.ageOptions(including: 7 * day).count == 5)
    }

    /// "No limit" size is offered only when already selected
    @Test("Размер 50 МБ → четыре варианта, без лимита → пятый «без ограничения»")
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
    @Test("7 дней, 50 МБ, без лимита, 1,5 МБ из 50 МБ → тексты по-русски")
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
    @Test("Москва в конфигурации, системный Токио, выбран UTC → Москва, Токио, UTC без повтора")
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
    @Test("Системный пояс UTC → Москва и один пункт UTC")
    func systemUTCIsListedOnce() throws {
        let moscow = try #require(TimeZone(identifier: "Europe/Moscow"))
        let utc = try #require(TimeZone(secondsFromGMT: .zero))

        #expect(
            SettingsModel.timeZoneOptions(configured: moscow, selected: utc, system: utc)
                == ["Europe/Moscow", utc.identifier]
        )
    }

    /// System and UTC are labeled in words, others by identifier
    @Test("Системный Токио, GMT, Europe/Moscow → «Системный», «UTC», «Europe/Moscow»")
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
    @Test("Системный пояс UTC → пункт UTC подписан «Системный»")
    func systemUTCIsTitledSystem() throws {
        let russian = Locale(identifier: "ru_RU")
        let utc = try #require(TimeZone(secondsFromGMT: .zero))

        #expect(
            SettingsModel.timeZoneTitle(utc.identifier, locale: russian, system: utc) == "Системный"
        )
    }

    /// New limit is saved immediately and reaches the model
    @Test("Возраст 1 день выбран → лимит в модели и у новой модели того же набора")
    func maxAgeIsSavedAndApplied() async throws {
        let model = SettingsModel(store: Fixtures.makeMoth(suite: self.suite))

        try await model.setMaxAge(86_400)

        let reopened = SettingsModel(store: Fixtures.makeMoth(suite: self.suite))
        #expect(model.retention.maxAge?.seconds == 86_400)
        #expect(reopened.retention.maxAge?.seconds == 86_400)
    }
}
#endif
