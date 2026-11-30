#if os(iOS)
import MothCore
import SwiftUI

/// Settings screen model
@MainActor
final class SettingsModel: ObservableObject {
    /// Categories whose settings are shown
    @Published private(set) var categories: [LogCategory]

    /// Snapshot of entry counts per category taken on open and after clearing, not live
    @Published private(set) var counts: [LogCategory: Int] = [:]

    /// Current storage limits
    @Published private(set) var retention: LogRetention

    /// Log size on disk in bytes, nil when not computed or not read yet
    @Published private(set) var usedSize: Int?

    /// Logger whose settings and entries the screen changes
    private let store: any LogStore

    /// Creates the model from a logger
    init(store: any LogStore) {
        self.store = store
        self.categories = store.categories
        self.retention = store.retention
    }

    /// Reloads the category list and each category's entry count from the logger
    func reload() async throws {
        let categories = self.store.categories
        var counts = [LogCategory: Int]()

        for category in categories {
            counts[category] = try await self.store.count(
                matching: LogQuery(categories: [category])
            )
        }

        self.categories = categories
        self.counts = counts
        self.usedSize = await self.store.storageSize()
    }

    /// Saves the entry age, removes older entries and reloads the counts
    func setMaxAge(_ maxAge: TimeInterval?) async throws {
        try await self.setRetention(
            LogRetention(
                maxAge: maxAge.map(LogRetention.Age.seconds),
                maxSize: self.retention.maxSize
            )
        )
    }

    /// Saves the log size, removes the oldest entries beyond it and reloads the counts
    func setMaxSize(_ maxSize: Int?) async throws {
        try await self.setRetention(
            LogRetention(
                maxAge: self.retention.maxAge,
                maxSize: maxSize.map(LogRetention.Size.bytes)
            )
        )
    }

    /// Returns whether output is enabled for the category
    func isEnabled(_ output: LogOutput, for category: LogCategory) -> Bool {
        return self.store.isEnabled(output, for: category)
    }

    /// Writes the toggle to the logger settings right away and updates the screen
    func setEnabled(_ isEnabled: Bool, output: LogOutput, for category: LogCategory) {
        self.store.setEnabled(isEnabled, output: output, for: category)
        self.objectWillChange.send()
    }

    /// Removes all entries of the category from the log and reloads the counts
    func clear(category: LogCategory) async throws {
        try await self.store.clear(matching: LogQuery(categories: [category]))
        try await self.reload()
    }

    /// Category card title "network · 842 entries", only the name before loading
    nonisolated static func title(
        for category: LogCategory,
        count: Int?,
        locale: Locale? = nil
    ) -> String {
        guard let count = count else {
            return category.rawValue
        }

        let format = locale.map { locale in
            return Strings.text(Constants.entriesKey, locale: locale)
        } ?? Strings.text(Constants.entriesKey)
        let entries = String(format: format, locale: locale ?? Locale.current, count)

        return DetailText.joined(category.rawValue, entries)
    }
}

// MARK: - Storage

extension SettingsModel {
    /// Entry age options: presets plus the current one if it is not among them
    nonisolated static func ageOptions(including current: TimeInterval?) -> [TimeInterval?] {
        return SettingsModel.options(Constants.ages, including: current, isUnlimitedOffered: true)
    }

    /// Log size options: presets plus the current one, "no limit" only when it is current
    nonisolated static func sizeOptions(including current: Int?) -> [Int?] {
        return SettingsModel.options(
            Constants.sizes,
            including: current,
            isUnlimitedOffered: current == nil
        )
    }

    /// Entry age in full words, "7 days"
    nonisolated static func ageText(_ maxAge: TimeInterval?, locale: Locale? = nil) -> String {
        guard let maxAge = maxAge else {
            return Strings.text(Constants.unlimitedKey, locale: locale)
        }

        return DurationFormatter(duration: maxAge, locale: locale).full
    }

    /// Log size "50 MB", with tenths when not round, nil gives "No limit"
    nonisolated static func sizeText(_ maxSize: Int?, locale: Locale? = nil) -> String {
        guard let maxSize = maxSize else {
            return Strings.text(Constants.unlimitedKey, locale: locale)
        }

        guard maxSize > .zero, maxSize % Constants.megabyte == .zero else {
            return DetailText.size(maxSize, locale: locale)
        }

        return String(
            format: Strings.text(Constants.megabytesKey, locale: locale),
            locale: locale ?? Locale.current,
            maxSize / Constants.megabyte
        )
    }

    /// Caption "Used 1.2 MB of 50 MB", or "Used 1.2 MB" without a size limit
    nonisolated static func usedText(_ used: Int, limit: Int?, locale: Locale? = nil) -> String {
        let usedSize = DetailText.size(used, locale: locale)

        guard let limit = limit else {
            return String(
                format: Strings.text(Constants.usedUnlimitedKey, locale: locale),
                usedSize
            )
        }

        return String(
            format: Strings.text(Constants.usedKey, locale: locale),
            usedSize,
            SettingsModel.sizeText(limit, locale: locale)
        )
    }
}

// MARK: - Time zone

extension SettingsModel {
    /// Menu time zone identifiers: configured, system, UTC and selected, without duplicates
    func timeZoneOptions(selected: TimeZone) -> [String] {
        return SettingsModel.timeZoneOptions(
            configured: self.store.configuredTimeZone,
            selected: selected
        )
    }

    /// Unique menu time zone identifiers ordered as configuration, system, UTC, selected
    nonisolated static func timeZoneOptions(
        configured: TimeZone,
        selected: TimeZone,
        system: TimeZone = TimeZone.current
    ) -> [String] {
        let identifiers = [configured, system, SettingsModel.utc, selected].map { zone in
            return zone.identifier
        }
        var seen = Set<String>()

        return identifiers.filter { identifier in return seen.insert(identifier).inserted }
    }

    /// Time zone name in the menu: "System", "UTC" or the identifier, `Europe/Moscow`
    nonisolated static func timeZoneTitle(
        _ identifier: String,
        locale: Locale? = nil,
        system: TimeZone = TimeZone.current
    ) -> String {
        if identifier == system.identifier {
            return Strings.text(Constants.deviceTimeZoneKey, locale: locale)
        }

        if identifier == SettingsModel.utc.identifier {
            return Strings.text(Constants.utcTimeZoneKey, locale: locale)
        }

        return identifier
    }
}

// MARK: - Helpers

private extension SettingsModel {
    /// Coordinated Universal Time, which Foundation calls GMT
    nonisolated static let utc = TimeZone(secondsFromGMT: .zero) ?? TimeZone.current

    /// Saves the limits, waits for the cleanup and reloads the counts and used size
    func setRetention(_ retention: LogRetention) async throws {
        self.retention = retention
        await self.store.setRetention(retention)
        try await self.reload()
    }

    /// Presets in ascending order with the current value, "no limit" last
    nonisolated static func options<Value: Comparable>(
        _ presets: [Value],
        including current: Value?,
        isUnlimitedOffered: Bool
    ) -> [Value?] {
        var values = presets

        if let current = current, values.contains(current) == false {
            values.append(current)
            values.sort()
        }

        let limited = values.map { value -> Value? in return value }

        switch isUnlimitedOffered {
        case true:
            return limited + [nil]

        case false:
            return limited
        }
    }
}

// MARK: - Constants

private extension SettingsModel {
    enum Constants {
        /// Entry count key, pluralized
        static let entriesKey = "settings.entries"

        /// No limit value key
        static let unlimitedKey = "settings.storage.unlimited"

        /// Whole megabytes size key
        static let megabytesKey = "settings.storage.megabytes"

        /// Used size with limit key
        static let usedKey = "settings.storage.used"

        /// System time zone key
        static let deviceTimeZoneKey = "settings.timeZone.device"

        /// UTC key
        static let utcTimeZoneKey = "settings.timeZone.utc"

        /// Used size without limit key
        static let usedUnlimitedKey = "settings.storage.usedUnlimited"

        /// One day in seconds
        static let day: TimeInterval = 24 * 60 * 60

        /// One megabyte in bytes
        static let megabyte = 1024 * 1024

        /// Preset entry age options: 1, 3, 7 and 30 days
        static let ages: [TimeInterval] = [1, 3, 7, 30].map { days in return days * day }

        /// Preset log size options: 10, 50, 100 and 250 MB
        static let sizes: [Int] = [10, 50, 100, 250].map { megabytes in
            return megabytes * megabyte
        }
    }
}
#endif
