/// Journal change for the live feed
package enum LogChange: Hashable, Sendable {
    /// Entry saved to storage, console-only entries do not get here
    case appended(LogEntry)

    /// Entries matching the query were removed
    case cleared(LogQuery)
}
