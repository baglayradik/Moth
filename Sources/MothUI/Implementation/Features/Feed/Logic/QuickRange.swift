#if os(iOS)
import Foundation

/// Quick range of the "Time" sheet
enum QuickRange: CaseIterable {
    /// Last 5 minutes
    case fiveMinutes

    /// Last 15 minutes
    case fifteenMinutes

    /// Last hour
    case hour

    /// Whole current launch
    case launch

    /// Range up to the newest entry, nil if the log is empty or the launch start is unknown
    nonisolated func range(latest: Date?, launchStart: Date?) -> Range<Date>? {
        guard let latest = latest else {
            return nil
        }

        switch self {
        case .fiveMinutes:
            return latest.addingTimeInterval(-Constants.fiveMinutes)..<latest

        case .fifteenMinutes:
            return latest.addingTimeInterval(-Constants.fifteenMinutes)..<latest

        case .hour:
            return latest.addingTimeInterval(-Constants.hour)..<latest

        case .launch:
            guard let launchStart = launchStart else {
                return nil
            }

            // The newest filtered entry can be older than the launch, then the range is empty
            return launchStart..<max(latest, launchStart)
        }
    }

    /// Localized chip title
    var title: String {
        switch self {
        case .fiveMinutes:
            return Strings.text(Constants.fiveMinutesKey)

        case .fifteenMinutes:
            return Strings.text(Constants.fifteenMinutesKey)

        case .hour:
            return Strings.text(Constants.hourKey)

        case .launch:
            return Strings.text(Constants.launchKey)
        }
    }
}

// MARK: - Constants

private extension QuickRange {
    enum Constants {
        /// "5 min" key
        static let fiveMinutesKey = "time.fiveMinutes"

        /// "15 min" key
        static let fifteenMinutesKey = "time.fifteenMinutes"

        /// "1 hour" key
        static let hourKey = "time.hour"

        /// "Whole launch" key
        static let launchKey = "time.launch"

        /// Five minutes in seconds
        static let fiveMinutes: TimeInterval = 300

        /// Fifteen minutes in seconds
        static let fifteenMinutes: TimeInterval = 900

        /// An hour in seconds
        static let hour: TimeInterval = 3_600
    }
}
#endif
