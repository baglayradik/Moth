/// Получатель записей лога после маскирования и обрезки
public protocol LogSink: Sendable {
    /// Назначение, по настройке которого у категории решается, отдавать ли запись получателю
    var output: LogOutput { get }

    /// Получает запись в потоке очереди, поэтому тяжёлую работу получатель уводит к себе
    func receive(_ entry: LogEntry)
}

// MARK: - Реализация по умолчанию

extension LogSink {
    /// По умолчанию получатель следует настройке записи в хранилище
    public var output: LogOutput {
        return .storage
    }
}
