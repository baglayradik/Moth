import os
@testable import MothCore

/// Получатель, который копит полученные записи для проверок в тестах
final class FakeSink: LogSink {
    /// Назначение, по настройке которого конвейер решает, отдавать ли запись
    let output: LogOutput

    /// Полученные записи в порядке получения
    private let received = OSAllocatedUnfairLock<[LogEntry]>(initialState: [])

    /// Создаёт получатель с заданным назначением
    init(output: LogOutput = .storage) {
        self.output = output
    }

    /// Сохраняет полученную запись
    func receive(_ entry: LogEntry) {
        self.received.withLock { entries in
            entries.append(entry)
        }
    }

    /// Полученные записи
    var entries: [LogEntry] {
        return self.received.withLock { entries in
            return entries
        }
    }
}
