/// Изменение журнала для живой ленты
package enum LogChange: Hashable, Sendable {
    /// Запись сохранена в хранилище, записи только для консоли сюда не попадают
    case appended(LogEntry)

    /// Удалены записи, подходящие под запрос
    case cleared(LogQuery)
}
