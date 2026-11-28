// MARK: - Чтение

extension Moth {
    /// Возвращает записи под запрос, включая поставленные в очередь до вызова
    public func entries(matching query: LogQuery = LogQuery()) async throws -> [LogEntry] {
        await self.pipeline.waitForQueue()

        return try await self.storage.entries(matching: query)
    }

    /// Страница записей в порядке запроса без его лимита и сдвига, limit меньше единицы – единица
    public func page(
        matching query: LogQuery = LogQuery(),
        after cursor: LogCursor? = nil,
        limit: Int = 100
    ) async throws -> LogPage {
        await self.pipeline.waitForQueue()

        return try await self.storage.page(
            matching: query,
            after: cursor,
            limit: Swift.max(limit, 1)
        )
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

    /// Новый поток изменений журнала, медленный подписчик хранит только 100 последних событий
    public var changes: AsyncStream<LogChange> {
        return self.pipeline.changes
    }
}
