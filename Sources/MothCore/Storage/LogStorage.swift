import Foundation

/// Постоянное или оперативное хранилище записей лога
protocol LogStorage: Sendable {
    /// Добавляет записи в хранилище
    func append(_ entries: [LogEntry]) async throws

    /// Возвращает записи, подходящие под запрос
    func entries(matching query: LogQuery) async throws -> [LogEntry]

    /// Страница записей под фильтры от старых к новым после курсора, без порядка и страницы запроса
    func page(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) async throws -> LogPage

    /// Считает записи, подходящие под фильтры, без учёта порядка и страницы
    func count(matching query: LogQuery) async throws -> Int

    /// Удаляет записи, подходящие под фильтры, без учёта порядка и страницы
    func remove(matching query: LogQuery) async throws

    /// Удаляет записи, не подходящие под лимиты хранения
    func applyRetention(_ retention: Moth.Retention, now: Date) async throws

    /// Повторно открывает хранилище, которое было недоступно, например до разблокировки устройства
    func reopenIfNeeded() async
}

// MARK: - Реализация по умолчанию

extension LogStorage {
    /// Хранилищу в памяти переоткрытие не нужно, поэтому метод ничего не делает
    func reopenIfNeeded() async {
        return
    }
}
