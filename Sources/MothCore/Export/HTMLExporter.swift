import Foundation

/// Собирает самодостаточную HTML-страницу из записей лога по шаблону из ресурсов
enum HTMLExporter {
    /// Текст страницы из записей от старых к новым
    /// - parameter launchEntries: Записи о запуске вне выборки со сведениями о запуске
    static func page(_ entries: [LogEntry], launchEntries: [LogEntry] = []) throws -> String {
        var builder = try HTMLExporter.Builder()
        builder.append(entries)

        return String(decoding: try builder.finish(launchEntries: launchEntries), as: UTF8.self)
    }
}
