import Foundation
@testable import MothCore

/// Хранилище в памяти, которое умеет задержать первую запись до разрешения теста
actor FakeStorage: LogStorage {
    /// Сохранённые записи в порядке добавления
    private(set) var stored: [LogEntry] = []

    /// Задерживать ли следующую запись до unblock
    private var blocksNextAppend: Bool

    /// Продолжение задержанной записи
    private var blockedAppend: CheckedContinuation<Void, Never>?

    /// Создаёт хранилище, которое при необходимости задержит первую запись
    init(blocksFirstAppend: Bool = false) {
        self.blocksNextAppend = blocksFirstAppend
    }

    /// Признак того, что запись ждёт разрешения теста
    var isAppendBlocked: Bool {
        return self.blockedAppend != nil
    }

    /// Отпускает задержанную запись
    func unblock() {
        self.blockedAppend?.resume()
        self.blockedAppend = nil
    }

    /// Добавляет записи, первую при необходимости задерживает
    func append(_ entries: [LogEntry]) async {
        if self.blocksNextAppend {
            self.blocksNextAppend = false

            await withCheckedContinuation { continuation in
                self.blockedAppend = continuation
            }
        }

        self.stored.append(contentsOf: entries)
    }

    /// Возвращает записи, подходящие под запрос
    func entries(matching query: LogQuery) -> [LogEntry] {
        return self.stored.applying(query)
    }

    /// Страница записей после курсора, номер вставки – номер в массиве
    func page(matching query: LogQuery, after cursor: LogCursor?, limit: Int) -> LogPage {
        let numbered = self.stored.enumerated().map { index, entry in
            return StoredEntry(seq: Int64(index), entry: entry)
        }

        return numbered.page(matching: query, after: cursor, limit: limit)
    }

    /// Считает записи, подходящие под фильтры запроса
    func count(matching query: LogQuery) -> Int {
        return self.stored.count { entry in return query.matches(entry) }
    }

    /// Сводка по записям, подходящим под фильтры запроса
    func summary(
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) -> LogSummary {
        return self.stored.summary(
            matching: query,
            bucketCount: bucketCount,
            slowThreshold: slowThreshold
        )
    }

    /// Удаляет записи, подходящие под фильтры запроса
    func remove(matching query: LogQuery) {
        self.stored.removeAll { entry in return query.matches(entry) }
    }

    /// Лимиты хранения не применяются
    func applyRetention(_ retention: LogRetention, now: Date) {
        return
    }

    /// Размер не измеряется
    func size() -> Int? {
        return nil
    }

    /// Переоткрывать нечего
    func reopenIfNeeded() {
        return
    }
}
