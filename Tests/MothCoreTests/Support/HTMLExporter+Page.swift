import Foundation
@testable import MothCore

extension HTMLExporter {
    /// Page text from entries ordered oldest to newest
    /// - parameter launchEntries: Launch entries outside the selection with launch metadata
    /// - parameter slowThreshold: Slow request threshold in seconds
    /// - parameter timeZone: Time zone of the entry times
    static func page(
        _ entries: [LogEntry],
        launchEntries: [LogEntry] = [],
        slowThreshold: TimeInterval = Moth.Configuration.Constants.slowRequestThreshold,
        timeZone: TimeZone = TimeZone.current
    ) throws -> String {
        var builder = try HTMLExporter.Builder(slowThreshold: slowThreshold, timeZone: timeZone)
        builder.append(entries)

        return String(decoding: try builder.finish(launchEntries: launchEntries), as: UTF8.self)
    }
}
