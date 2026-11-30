import Foundation

extension Moth {
    /// Logger settings, passed once when creating `Moth`
    public struct Configuration: Sendable {
        /// Where entries are stored
        public var storage: Moth.Storage

        /// Storage limits for entries
        public var retention: LogRetention

        /// Lowest level of an entry that gets into the log
        public var minimumLevel: LogLevel

        /// Rules for hiding personal data
        public var masking: Moth.Masking?

        /// Sinks that receive entries
        public var sinks: [any LogSink]

        /// App categories shown in the settings screen
        public var categories: [LogCategory]

        /// App values added to the launch entry next to the OS, device, version and build
        public var launchInfo: [String: String]

        /// Texts in an entry longer than this, in UTF-8 bytes, are truncated
        public var maxTextSize: Int

        /// UserDefaults suite for category settings
        public var settingsSuiteName: String?

        /// Slow request threshold in seconds
        public var slowRequestThreshold: TimeInterval

        /// Default time zone of entry times in the viewer and export
        public var timeZone: TimeZone

        /// Creates settings, by default SQLite for 7 days and 50 MB, info level and the system log
        public init(
            storage: Moth.Storage = Moth.Storage.sqlite(),
            retention: LogRetention = LogRetention.defaultLimits,
            minimumLevel: LogLevel = LogLevel.info,
            masking: Moth.Masking? = Moth.Masking(),
            sinks: [any LogSink] = [OSLogSink()],
            categories: [LogCategory] = [],
            launchInfo: [String: String] = [:],
            maxTextSize: Int = Configuration.Constants.maxTextSize,
            settingsSuiteName: String? = nil,
            slowRequestThreshold: TimeInterval = Configuration.Constants.slowRequestThreshold,
            timeZone: TimeZone = TimeZone.current
        ) {
            self.storage = storage
            self.retention = retention
            self.minimumLevel = minimumLevel
            self.masking = masking
            self.sinks = sinks
            self.categories = categories
            self.launchInfo = launchInfo
            self.maxTextSize = maxTextSize
            self.settingsSuiteName = settingsSuiteName
            self.slowRequestThreshold = slowRequestThreshold
            self.timeZone = timeZone
        }
    }
}

// MARK: - Constants

extension Moth.Configuration {
    // Default arguments of the public init may only use usable-from-inline declarations
    @usableFromInline
    enum Constants {
        /// Default limit of a text in an entry, 32 KB
        @usableFromInline static let maxTextSize = 32 * 1024

        /// Default threshold of a slow network request, 1 second
        @usableFromInline static let slowRequestThreshold: TimeInterval = 1
    }
}
