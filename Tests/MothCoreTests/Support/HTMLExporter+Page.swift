import Foundation
@testable import MothCore

extension HTMLExporter {
    /// Текст страницы из записей от старых к новым
    /// - parameter launchEntries: Записи о запуске вне выборки с метаданными запуска
    /// - parameter slowThreshold: Порог медленного запроса в секундах
    /// - parameter timeZone: Часовой пояс времени записей
    static func page(
        _ entries: [LogEntry],
        launchEntries: [LogEntry] = [],
        slowThreshold: TimeInterval = Moth.Configuration.defaultSlowRequestThreshold,
        timeZone: TimeZone = TimeZone.current
    ) throws -> String {
        var builder = try HTMLExporter.Builder(slowThreshold: slowThreshold, timeZone: timeZone)
        builder.append(entries)

        return String(decoding: try builder.finish(launchEntries: launchEntries), as: UTF8.self)
    }
}
