#if os(iOS)
import Foundation
import Testing
@testable import MothUI

/// MothUI text language selection tests
struct StringsTests {
    /// Russian among the app languages gives the Russian translation
    @Test("Приложение на русском → тексты на русском")
    func russianAppGetsRussian() {
        let bundle = Strings.bundle(for: ["ru-RU", "en"])

        #expect(bundle.localizedString(forKey: "feed.done", value: nil, table: nil) == "Готово")
    }

    /// First language without a translation is skipped, the next translated one is used
    @Test("Первый язык без перевода → следующий язык приложения")
    func untranslatedLanguageIsSkipped() {
        let bundle = Strings.bundle(for: ["de", "ru"])

        #expect(bundle.localizedString(forKey: "feed.done", value: nil, table: nil) == "Готово")
    }

    /// No translated language → English
    @Test("Языка приложения нет среди переводов → английский")
    func unknownLanguageFallsBackToEnglish() {
        let bundle = Strings.bundle(for: ["de"])

        #expect(bundle.localizedString(forKey: "feed.done", value: nil, table: nil) == "Done")
    }
}
#endif
