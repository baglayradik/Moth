#if os(iOS)
import Foundation
import Testing
@testable import MothUI

/// MothUI text language selection tests
struct StringsTests {
    /// Russian among the app languages gives the Russian translation
    @Test("App in Russian → texts in Russian")
    func russianAppGetsRussian() {
        let bundle = Strings.bundle(for: ["ru-RU", "en"])

        #expect(bundle.localizedString(forKey: "feed.done", value: nil, table: nil) == "Готово")
    }

    /// First language without a translation is skipped, the next translated one is used
    @Test("First language without a translation → next app language")
    func untranslatedLanguageIsSkipped() {
        let bundle = Strings.bundle(for: ["de", "ru"])

        #expect(bundle.localizedString(forKey: "feed.done", value: nil, table: nil) == "Готово")
    }

    /// No translated language → English
    @Test("App language not among translations → English")
    func unknownLanguageFallsBackToEnglish() {
        let bundle = Strings.bundle(for: ["de"])

        #expect(bundle.localizedString(forKey: "feed.done", value: nil, table: nil) == "Done")
    }
}
#endif
