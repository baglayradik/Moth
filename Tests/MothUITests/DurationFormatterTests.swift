#if os(iOS)
import Foundation
import Testing
@testable import MothUI

/// Long period duration tests
struct DurationFormatterTests {
    /// Russian locale
    private let russian = Locale(identifier: "ru_RU")

    /// English locale
    private let english = Locale(identifier: "en_US")

    /// Period is shown with at most two time units in the locale language
    @Test("Periods → 45 s, 5 min, 1 h 20 min in Russian, en – «5 min»")
    func spanUsesTwoUnitsAtMost() {
        #expect(DurationFormatter(duration: 45, locale: self.russian).span == "45 с")
        #expect(DurationFormatter(duration: 300, locale: self.russian).span == "5 мин")
        #expect(DurationFormatter(duration: 4_810, locale: self.russian).span == "1 ч 20 мин")
        #expect(DurationFormatter(duration: 300, locale: self.english).span == "5 min")
    }
}
#endif
