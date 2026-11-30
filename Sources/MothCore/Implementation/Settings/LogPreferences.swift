import Foundation

/// Retention limits and time zone chosen on the device, saved in UserDefaults
final class LogPreferences: Sendable {
    /// Settings storage
    nonisolated(unsafe) private let defaults: UserDefaults

    /// Retention limits chosen on the device, nil when never chosen
    private let savedRetention: Locked<LogRetention?>

    /// Entry time zone chosen on the device, nil when never chosen
    private let savedTimeZone: Locked<TimeZone?>

    /// Reads saved settings from the UserDefaults suite or the standard one
    init(suiteName: String?) {
        let defaults = UserDefaults.moth(suiteName: suiteName)
        let timeZone = defaults.string(forKey: Constants.timeZoneKey).flatMap { identifier in
            return TimeZone(identifier: identifier)
        }

        self.defaults = defaults
        self.savedRetention = Locked(LogPreferences.retention(in: defaults))
        self.savedTimeZone = Locked(timeZone)
    }

    /// Retention limits chosen on the device, nil means the configuration limits apply
    var retention: LogRetention? {
        return self.savedRetention.withLock { retention in return retention }
    }

    /// Saves retention limits, a missing limit is saved as unlimited
    func setRetention(_ retention: LogRetention) {
        self.savedRetention.withLock { saved in
            saved = retention

            var stored: [String: Any] = [:]
            stored[Constants.maxAgeKey] = retention.maxAge?.seconds
            stored[Constants.maxSizeKey] = retention.maxSize?.bytes
            self.defaults.set(stored, forKey: Constants.retentionKey)
        }
    }

    /// Time zone chosen on the device, nil means the configuration time zone applies
    var timeZone: TimeZone? {
        return self.savedTimeZone.withLock { timeZone in return timeZone }
    }

    /// Saves the entry time zone by its identifier
    func setTimeZone(_ timeZone: TimeZone) {
        self.savedTimeZone.withLock { saved in
            saved = timeZone
            self.defaults.set(timeZone.identifier, forKey: Constants.timeZoneKey)
        }
    }
}

// MARK: - Reading settings

private extension LogPreferences {
    /// Saved limits, nil without a saved dictionary, a limit without a value is unlimited
    static func retention(in defaults: UserDefaults) -> LogRetention? {
        guard let stored = defaults.dictionary(forKey: Constants.retentionKey) else {
            return nil
        }

        return LogRetention(
            maxAge: (stored[Constants.maxAgeKey] as? TimeInterval).map(LogRetention.Age.seconds),
            maxSize: (stored[Constants.maxSizeKey] as? Int).map(LogRetention.Size.bytes)
        )
    }
}

// MARK: - Constants

private extension LogPreferences {
    enum Constants {
        /// UserDefaults key of the retention limits
        static let retentionKey = "moth.retention"

        /// Key of the maximum age in the limits dictionary
        static let maxAgeKey = "moth.maxAge"

        /// Key of the maximum size in the limits dictionary
        static let maxSizeKey = "moth.maxSize"

        /// UserDefaults key of the time zone
        static let timeZoneKey = "moth.timeZone"
    }
}
