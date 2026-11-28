#if os(iOS)
import Foundation
import Testing
@testable import MothUI

/// Тесты выбора языка текстов MothUI
struct StringsTests {
    /// Русский среди языков приложения даёт русский перевод
    @Test("Приложение на русском → тексты на русском")
    func russianAppGetsRussian() {
        let bundle = Strings.bundle(for: ["ru-RU", "en"])

        #expect(bundle.localizedString(forKey: "feed.done", value: nil, table: nil) == "Готово")
    }

    /// Первый язык без перевода пропускается, берётся следующий с переводом
    @Test("Первый язык без перевода → следующий язык приложения")
    func untranslatedLanguageIsSkipped() {
        let bundle = Strings.bundle(for: ["de", "ru"])

        #expect(bundle.localizedString(forKey: "feed.done", value: nil, table: nil) == "Готово")
    }

    /// Ни одного языка с переводом – английский
    @Test("Языка приложения нет среди переводов → английский")
    func unknownLanguageFallsBackToEnglish() {
        let bundle = Strings.bundle(for: ["de"])

        #expect(bundle.localizedString(forKey: "feed.done", value: nil, table: nil) == "Done")
    }
}
#endif
