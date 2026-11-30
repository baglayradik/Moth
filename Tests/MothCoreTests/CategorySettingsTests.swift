import Foundation
import Testing
@testable import MothCore

struct CategorySettingsTests {
    @Test("Defaults are storage on and console by flag")
    func defaultsAreStorageOnConsoleByFlag() {
        let suite = CategorySettingsTests.makeSuite()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        let off = CategorySettings(
            suiteName: suite,
            configuredCategories: [],
            isConsoleEnabledByDefault: false
        )
        #expect(off.isEnabled(.storage, for: Constants.payments))
        #expect(off.isEnabled(.console, for: Constants.payments) == false)

        let on = CategorySettings(
            suiteName: suite,
            configuredCategories: [],
            isConsoleEnabledByDefault: true
        )
        #expect(on.isEnabled(.console, for: Constants.payments))
    }

    @Test("Setting persists across instances")
    func settingPersistsAcrossInstances() {
        let suite = CategorySettingsTests.makeSuite()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        let first = CategorySettings(
            suiteName: suite,
            configuredCategories: [],
            isConsoleEnabledByDefault: false
        )
        first.setEnabled(false, output: .storage, for: Constants.payments)

        let second = CategorySettings(
            suiteName: suite,
            configuredCategories: [],
            isConsoleEnabledByDefault: false
        )
        #expect(second.isEnabled(.storage, for: Constants.payments) == false)
        #expect(second.isEnabled(.storage, for: Constants.chat))
    }

    @Test("Known categories include built-in, configured and saved")
    func knownCategoriesIncludeBuiltInConfiguredAndSaved() {
        let suite = CategorySettingsTests.makeSuite()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        let saving = CategorySettings(
            suiteName: suite,
            configuredCategories: [],
            isConsoleEnabledByDefault: false
        )
        saving.setEnabled(false, output: .console, for: Constants.chat)

        let settings = CategorySettings(
            suiteName: suite,
            configuredCategories: [Constants.payments, .network],
            isConsoleEnabledByDefault: false
        )
        let expected = LogCategory.builtIn + [Constants.payments, Constants.chat]
        #expect(settings.knownCategories == expected)
    }

    @Test("Disabled unconfigured category stays known")
    func disabledCategoryStaysKnown() {
        let suite = CategorySettingsTests.makeSuite()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        let settings = CategorySettings(
            suiteName: suite,
            configuredCategories: [],
            isConsoleEnabledByDefault: false
        )
        settings.setEnabled(false, output: .storage, for: Constants.legacy)
        #expect(settings.knownCategories.contains(Constants.legacy))
    }

    @Test("Garbage saved value is ignored")
    func garbageSavedValueIsIgnored() {
        let suite = CategorySettingsTests.makeSuite()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        UserDefaults(suiteName: suite)?.set("garbage", forKey: Constants.settingsKey)
        let settings = CategorySettings(
            suiteName: suite,
            configuredCategories: [],
            isConsoleEnabledByDefault: false
        )
        #expect(settings.isEnabled(.storage, for: Constants.payments))
        #expect(settings.knownCategories == LogCategory.builtIn)
    }

    @Test("Broken saved category does not drop the others")
    func brokenSavedCategoryKeepsOthers() {
        let suite = CategorySettingsTests.makeSuite()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        let saved: [String: Any] = [
            Constants.payments.rawValue: ["storage": false],
            "chat": ["storage": "garbage"],
        ]
        UserDefaults(suiteName: suite)?.set(saved, forKey: Constants.settingsKey)
        let settings = CategorySettings(
            suiteName: suite,
            configuredCategories: [],
            isConsoleEnabledByDefault: false
        )
        #expect(settings.isEnabled(.storage, for: Constants.payments) == false)
        #expect(settings.isEnabled(.storage, for: LogCategory(rawValue: "chat")))
    }
}

// MARK: - Вспомогательные методы

private extension CategorySettingsTests {
    /// Уникальное имя набора UserDefaults для теста
    static func makeSuite() -> String {
        return "moth.tests.\(UUID())"
    }
}

// MARK: - Константы

private extension CategorySettingsTests {
    enum Constants {
        /// Ключ UserDefaults, под которым хранятся настройки
        static let settingsKey = "moth.settings"

        /// Категория с настройками
        static let payments: LogCategory = "payments"

        /// Категория, чьи настройки сохраняются в другом экземпляре
        static let chat: LogCategory = "chat"

        /// Категория, которой нет в конфигурации
        static let legacy: LogCategory = "legacy"
    }
}
