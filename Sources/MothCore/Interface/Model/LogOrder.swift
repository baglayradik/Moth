/// Order in which a query returns entries
public enum LogOrder: Hashable, Sendable {
    /// Newest entries first
    case newestFirst

    /// Oldest entries first
    case oldestFirst
}
