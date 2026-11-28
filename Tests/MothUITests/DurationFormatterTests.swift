#if os(iOS)
import Foundation
import Testing
@testable import MothUI

/// Тесты длительности длинных периодов
struct DurationFormatterTests {
    /// Русская локаль
    private let russian = Locale(identifier: "ru_RU")

    /// Английская локаль
    private let english = Locale(identifier: "en_US")

    /// Период показывается не больше чем двумя единицами времени на языке локали
    @Test("Периоды → «45 с», «5 мин», «1 ч 20 мин», en – «5 min»")
    func spanUsesTwoUnitsAtMost() {
        #expect(DurationFormatter(duration: 45, locale: self.russian).span == "45 с")
        #expect(DurationFormatter(duration: 300, locale: self.russian).span == "5 мин")
        #expect(DurationFormatter(duration: 4_810, locale: self.russian).span == "1 ч 20 мин")
        #expect(DurationFormatter(duration: 300, locale: self.english).span == "5 min")
    }
}
#endif
