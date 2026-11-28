// MARK: - Чтение

extension Moth {
    /// Возвращает записи под запрос, включая поставленные в очередь до вызова
    public func entries(matching query: LogQuery = LogQuery()) async throws -> [LogEntry] {
        await self.pipeline.waitForQueue()

        return try await self.storage.entries(matching: query)
    }

    /// Считает записи под фильтры запроса, включая поставленные в очередь до вызова
    public func count(matching query: LogQuery = LogQuery()) async throws -> Int {
        await self.pipeline.waitForQueue()

        return try await self.storage.count(matching: query)
    }

    /// Удаляет записи под фильтры запроса, включая поставленные в очередь до вызова
    public func clear(matching query: LogQuery = LogQuery()) async throws {
        try await self.pipeline.clear(matching: query)
    }

    /// Новый поток изменений журнала, у каждого обращения свой подписчик
    public var changes: AsyncStream<LogChange> {
        return self.pipeline.changes
    }
}
