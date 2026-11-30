import Foundation

/// Per-category output settings saved in UserDefaults
final class CategorySettings: Sendable {
    /// Settings storage
    nonisolated(unsafe) private let defaults: UserDefaults

    /// Categories passed in the configuration
    private let configuredCategories: [LogCategory]

    /// Whether console output is on until a setting is saved
    private let isConsoleEnabledByDefault: Bool

    /// Saved settings by category name and output name
    private let saved: Locked<[String: [String: Bool]]>

    /// Reads saved settings from the UserDefaults suite or the standard one
    init(
        suiteName: String?,
        configuredCategories: [LogCategory],
        isConsoleEnabledByDefault: Bool
    ) {
        let defaults = UserDefaults.moth(suiteName: suiteName)
        let rawSettings = defaults.dictionary(forKey: Constants.key) ?? [:]
        // A category with a malformed value is treated as missing
        let savedSettings = rawSettings.compactMapValues { outputs in
            return outputs as? [String: Bool]
        }

        self.defaults = defaults
        self.configuredCategories = configuredCategories
        self.isConsoleEnabledByDefault = isConsoleEnabledByDefault
        self.saved = Locked(savedSettings)
    }

    /// Returns whether the output is enabled for the category
    func isEnabled(_ output: LogOutput, for category: LogCategory) -> Bool {
        let value = self.saved.withLock { saved in
            return saved[category.rawValue]?[output.rawValue]
        }

        switch output {
        case LogOutput.storage:
            return value ?? Constants.isStorageEnabledByDefault

        default:
            // The console and other outputs follow the console default
            return value ?? self.isConsoleEnabledByDefault
        }
    }

    /// Turns the output on or off for the category and saves the setting at once
    func setEnabled(_ isEnabled: Bool, output: LogOutput, for category: LogCategory) {
        self.saved.withLock { state in
            state[category.rawValue, default: [:]][output.rawValue] = isEnabled
            self.defaults.set(state, forKey: Constants.key)
        }
    }

    /// Built-in, configured and saved categories without duplicates
    var knownCategories: [LogCategory] {
        let savedNames = self.saved.withLock { saved in return saved.keys.sorted() }
        let savedCategories = savedNames.map { name in return LogCategory(rawValue: name) }

        var seen = Set<LogCategory>()

        // Keeps the first appearance of each category
        return (LogCategory.builtIn + self.configuredCategories + savedCategories)
            .filter { category in return seen.insert(category).inserted }
    }
}

// MARK: - Constants

private extension CategorySettings {
    enum Constants {
        /// UserDefaults key of the settings
        static let key = "moth.settings"

        /// Whether storage output is on until a setting is saved
        static let isStorageEnabledByDefault = true
    }
}
