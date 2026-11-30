#if os(iOS)
import Foundation
import Testing
@testable import MothUI

/// "Time" sheet quick range tests
struct QuickRangeTests {
    /// Minutes and hour count back from the newest entry
    @Test("5 min, 15 min, 1 hour → range of that length ending at the newest entry")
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

    /// "Whole launch" runs from the current launch start to the newest entry
    @Test("Whole launch → from the launch start to the newest entry")
    func launchRangeStartsAtLaunch() {
        let latest = Date(timeIntervalSince1970: Constants.latest)
        let start = Date(timeIntervalSince1970: Constants.launchStart)

        #expect(QuickRange.launch.range(latest: latest, launchStart: start) == start..<latest)
    }

    /// Newest entry older than the launch start → empty range, not inverted
    @Test("Newest entry before the launch start → empty range from the launch start")
    func launchRangeAfterLatestIsEmpty() {
        let latest = Date(timeIntervalSince1970: Constants.launchStart)
        let start = Date(timeIntervalSince1970: Constants.latest)

        #expect(QuickRange.launch.range(latest: latest, launchStart: start) == start..<start)
    }

    /// No entries or no launch start → no range
    @Test("Empty log or unknown launch start → nil")
    func missingDatesGiveNoRange() {
        let latest = Date(timeIntervalSince1970: Constants.latest)

        #expect(QuickRange.allCases.allSatisfy { quick in
            return quick.range(latest: nil, launchStart: latest) == nil
        })
        #expect(QuickRange.launch.range(latest: latest, launchStart: nil) == nil)
        #expect(QuickRange.hour.range(latest: latest, launchStart: nil) != nil)
    }
}

// MARK: - Constants

private extension QuickRangeTests {
    enum Constants {
        /// Newest entry date in seconds since 1970
        static let latest: TimeInterval = 10_000

        /// Launch start date in seconds since 1970
        static let launchStart: TimeInterval = 9_000
    }
}
#endif
