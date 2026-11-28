#if os(iOS)
import Foundation
import Testing
@testable import MothUI

/// Тесты быстрых диапазонов шторки «Время»
struct QuickRangeTests {
    /// Минуты и час отсчитываются назад от новейшей записи
    @Test("5 мин, 15 мин, 1 час → диапазон длиной в столько, кончается на новейшей записи")
    func durationRangesEndAtLatestEntry() {
        let latest = Date(timeIntervalSince1970: Constants.latest)
        let start = Date(timeIntervalSince1970: Constants.launchStart)

        #expect(
            QuickRange.fiveMinutes.range(latest: latest, launchStart: start)
                == latest.addingTimeInterval(-300)..<latest
        )
        #expect(
            QuickRange.fifteenMinutes.range(latest: latest, launchStart: start)
                == latest.addingTimeInterval(-900)..<latest
        )
        #expect(
            QuickRange.hour.range(latest: latest, launchStart: start)
                == latest.addingTimeInterval(-3_600)..<latest
        )
    }

    /// «Весь запуск» идёт от начала текущего запуска до новейшей записи
    @Test("Весь запуск → от начала запуска до новейшей записи")
    func launchRangeStartsAtLaunch() {
        let latest = Date(timeIntervalSince1970: Constants.latest)
        let start = Date(timeIntervalSince1970: Constants.launchStart)

        #expect(QuickRange.launch.range(latest: latest, launchStart: start) == start..<latest)
    }

    /// Новейшая запись старше начала запуска – диапазон пуст, а не перевёрнут
    @Test("Новейшая запись до начала запуска → пустой диапазон от начала запуска")
    func launchRangeAfterLatestIsEmpty() {
        let latest = Date(timeIntervalSince1970: Constants.launchStart)
        let start = Date(timeIntervalSince1970: Constants.latest)

        #expect(QuickRange.launch.range(latest: latest, launchStart: start) == start..<start)
    }

    /// Без записей или без начала запуска диапазона нет
    @Test("Пустой журнал или неизвестное начало запуска → nil")
    func missingDatesGiveNoRange() {
        let latest = Date(timeIntervalSince1970: Constants.latest)

        #expect(QuickRange.allCases.allSatisfy { quick in
            return quick.range(latest: nil, launchStart: latest) == nil
        })
        #expect(QuickRange.launch.range(latest: latest, launchStart: nil) == nil)
        #expect(QuickRange.hour.range(latest: latest, launchStart: nil) != nil)
    }
}

// MARK: - Константы

private extension QuickRangeTests {
    enum Constants {
        /// Дата новейшей записи в секундах от 1970 года
        static let latest: TimeInterval = 10_000

        /// Дата начала запуска в секундах от 1970 года
        static let launchStart: TimeInterval = 9_000
    }
}
#endif
