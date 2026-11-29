import Foundation

extension Moth {
    /// Logger settings, passed once when creating `Moth`
    public struct Configuration: Sendable {
        /// Default size limit of a text field, 32 KB
        public static let defaultMaxFieldSize = 32 * 1024

        /// Default threshold of a slow network request, 1 second
        public static let defaultSlowRequestThreshold: TimeInterval = 1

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

        /// App metadata added to the launch entry
        public var launchMetadata: [String: String]

        /// Size limit of a single text field of an entry, in UTF-8 bytes
        public var maxFieldSize: Int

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
            launchMetadata: [String: String] = [:],
            maxFieldSize: Int = Configuration.defaultMaxFieldSize,
            settingsSuiteName: String? = nil,
            slowRequestThreshold: TimeInterval = Configuration.defaultSlowRequestThreshold,
            timeZone: TimeZone = TimeZone.current
        ) {
            self.storage = storage
            self.retention = retention
            self.minimumLevel = minimumLevel
            self.masking = masking
            self.sinks = sinks
            self.categories = categories
            self.launchMetadata = launchMetadata
            self.maxFieldSize = maxFieldSize
            self.settingsSuiteName = settingsSuiteName
            self.slowRequestThreshold = slowRequestThreshold
            self.timeZone = timeZone
        }
    }
}
