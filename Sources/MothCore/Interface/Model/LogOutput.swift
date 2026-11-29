/// Destination of entries, enabled or disabled per category
public struct LogOutput: RawRepresentable, Hashable, Sendable {
    /// Log storage and sinks such as Crashlytics
    public static let storage = LogOutput(rawValue: "storage")

    /// Xcode console and Console.app through os.Logger
    public static let console = LogOutput(rawValue: "console")

    /// Name of the destination, the category setting is saved under it
    public let rawValue: String

    /// Creates a destination with the given name
    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}
