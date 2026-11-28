/// Порядок, в котором запрос возвращает записи
public enum LogOrder: Hashable, Sendable {
    /// Сначала новые записи
    case newestFirst

    /// Сначала старые записи
    case oldestFirst
}
