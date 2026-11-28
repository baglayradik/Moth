import Foundation

/// Собирает самодостаточную HTML-страницу из записей лога по шаблону из ресурсов
enum HTMLExporter {
    /// Текст страницы из записей от старых к новым
    /// - parameter launchEntries: Записи о запуске вне выборки со сведениями о запуске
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
