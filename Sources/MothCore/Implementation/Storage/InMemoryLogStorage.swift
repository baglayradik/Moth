import Foundation

/// Хранилище, которое держит самые новые записи лога в памяти
actor InMemoryLogStorage {
    /// Записи с номерами вставки в порядке вставки
    private var stored: [StoredEntry] = []

    /// Номер вставки следующей записи
    private var nextSeq: Int64 = .zero

    /// Наибольшее число записей в памяти
    private let limit: Int

    init(limit: Int) {
        self.limit = limit
    }
}

// MARK: - LogStorage

extension InMemoryLogStorage: LogStorage {
    /// Добавляет записи и отбрасывает самые старые сверх лимита
    func append(_ entries: [LogEntry]) {
        let numbered = entries.enumerated().map { index, entry in
            return StoredEntry(seq: self.nextSeq + Int64(index), entry: entry)
        }

        self.nextSeq += Int64(entries.count)
        self.stored.append(contentsOf: numbered)

        let overflow = self.stored.count - self.limit

        guard overflow > 0 else {
            return
        }

        self.stored.removeFirst(overflow)
    }

    /// Возвращает записи, подходящие под запрос
    func entries(matching query: LogQuery) -> [LogEntry] {
        return self.stored.map { stored in return stored.entry }.applying(query)
    }

    /// Страница записей после позиции вставки, удаление других записей её не сдвигает
    func page(matching query: LogQuery, after cursor: LogCursor?, limit: Int) -> LogPage {
        return self.stored.page(matching: query, after: cursor, limit: limit)
    }

    /// Считает записи, подходящие под фильтры запроса
    func count(matching query: LogQuery) -> Int {
        return self.stored.count { stored in return query.matches(stored.entry) }
    }

    /// Сводка по записям, подходящим под фильтры запроса
    func summary(
        matching query: LogQuery,
        bucketCount: Int,
        slowThreshold: TimeInterval
    ) -> LogSummary {
        return self.stored
            .map { stored in return stored.entry }
            .summary(matching: query, bucketCount: bucketCount, slowThreshold: slowThreshold)
    }

    /// Удаляет записи, подходящие под фильтры запроса
    func remove(matching query: LogQuery) {
        self.stored.removeAll { stored in return query.matches(stored.entry) }
    }

    /// Удаляет записи старше maxAge, лимит maxSize к памяти не применяется
    func applyRetention(_ retention: LogRetention, now: Date) {
        guard let maxAge = retention.maxAge?.seconds else {
            return
        }

        let threshold = now.addingTimeInterval(-maxAge)

        self.stored.removeAll { stored in return stored.entry.date < threshold }
    }
}
