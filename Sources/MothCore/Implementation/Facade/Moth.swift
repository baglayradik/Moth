import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Library entry point for writing, reading and configuring the log
public final class Moth: Sendable {
    /// ID of the current app launch
    public let launchID: UUID

    /// Slow request threshold in seconds, already validated as finite and above zero
    package let slowRequestThreshold: TimeInterval

    /// Time zone from the configuration, used until another one is picked on the device
    package let configuredTimeZone: TimeZone

    /// Lowest level of an entry that gets into the log
    let minimumLevel: LogLevel

    /// Entry storage
    let storage: any LogStorage

    /// Output settings per category
    let settings: CategorySettings

    /// Retention limits and time zone picked on the device
    let preferences: LogPreferences

    /// Entry outputs: storage, console and sink outputs
    let outputs: [LogOutput]

    /// Masking rules applied to entries on export
    let masking: Moth.Masking?

    /// Write queue
    let pipeline: LogPipeline

    /// Current time for entry dates with millisecond precision
    let now: @Sendable () -> Date

    #if canImport(UIKit)
    /// Protected data availability observer, removed in deinit
    nonisolated(unsafe) private let protectedDataObserver: any NSObjectProtocol
    #endif

    /// Creates a logger and writes the launch entry
    public convenience init(configuration: Moth.Configuration = Moth.Configuration()) {
        self.init(configuration: configuration, now: { return Date() })
    }

    /// Creates a logger with the given time source
    init(
        configuration: Moth.Configuration,
        now: @escaping @Sendable () -> Date
    ) {
        let storage = Moth.makeStorage(configuration.storage)
        let maxTextSize = max(configuration.maxTextSize, Constants.minimumLimit)
        let settings = CategorySettings(
            suiteName: configuration.settingsSuiteName,
            configuredCategories: configuration.categories,
            isConsoleEnabledByDefault: Moth.isConsoleEnabledByDefault
        )

        let preferences = LogPreferences(suiteName: configuration.settingsSuiteName)

        let launchID = UUID()
        // SQLite stores milliseconds, without rounding a read entry would differ from a new one
        let roundedNow: @Sendable () -> Date = { return Moth.wholeMilliseconds(now()) }

        self.launchID = launchID
        let threshold = configuration.slowRequestThreshold
        self.slowRequestThreshold = threshold.isFinite && threshold > .zero
            ? threshold
            : Moth.Configuration.defaultSlowRequestThreshold
        self.configuredTimeZone = configuration.timeZone
        self.minimumLevel = configuration.minimumLevel
        self.storage = storage
        self.settings = settings
        self.preferences = preferences
        self.outputs = [LogOutput.storage, LogOutput.console] + configuration.sinks.map { sink in
            return sink.output
        }
        self.masking = configuration.masking
        self.now = roundedNow
        self.pipeline = LogPipeline(
            storage: storage,
            sinks: configuration.sinks,
            masking: configuration.masking,
            truncator: LogTruncator(maxTextSize: maxTextSize),
            settings: settings,
            retention: preferences.retention ?? configuration.retention,
            now: roundedNow,
            launchID: launchID
        )

        #if canImport(UIKit)
        self.protectedDataObserver = Moth.observeProtectedData(reopening: storage)
        #endif

        self.enqueueLaunchEntry(launchInfo: configuration.launchInfo)
    }

    deinit {
        #if canImport(UIKit)
        NotificationCenter.default.removeObserver(self.protectedDataObserver)
        #endif
    }
}

// MARK: - Creation

private extension Moth {
    /// Creates storage from the setting, the in-memory limit is at least one entry
    static func makeStorage(_ storage: Moth.Storage) -> any LogStorage {
        switch storage.kind {
        case let .sqlite(directory):
            return SQLiteLogStorage(directory: directory ?? SQLiteLogStorage.defaultDirectory)

        case let .inMemory(limit):
            return InMemoryLogStorage(limit: max(limit, Constants.minimumLimit))
        }
    }

    /// Date rounded to whole milliseconds since 1970 so it reads back exactly from JSON
    static func wholeMilliseconds(_ date: Date) -> Date {
        let milliseconds = (date.timeIntervalSince1970 * Constants.millisecondsInSecond).rounded()

        return Date(timeIntervalSince1970: milliseconds / Constants.millisecondsInSecond)
    }

    /// Whether console output is on until the category setting is saved
    static var isConsoleEnabledByDefault: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    #if canImport(UIKit)
    /// Reopens storage when protected files become available after unlock
    static func observeProtectedData(reopening storage: any LogStorage) -> any NSObjectProtocol {
        return NotificationCenter.default.addObserver(
            forName: UIApplication.protectedDataDidBecomeAvailableNotification,
            object: nil,
            queue: nil
        ) { _ in
            Task {
                await storage.reopenIfNeeded()
            }
        }
    }
    #endif
}

// MARK: - Constants

private extension Moth {
    enum Constants {
        /// Smallest allowed limit for the field size and the in-memory storage
        static let minimumLimit = 1

        /// Number of milliseconds in a second
        static let millisecondsInSecond: TimeInterval = 1000
    }
}
