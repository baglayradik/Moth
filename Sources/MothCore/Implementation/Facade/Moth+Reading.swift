// MARK: - Чтение

extension Moth: LogStore {
    /// Возвращает записи под запрос, включая поставленные в очередь до вызова
    public func entries(matching query: LogQuery = LogQuery()) async throws -> [LogEntry] {
        await self.pipeline.waitForQueue()

        return try await self.storage.entries(matching: query)
    }

    /// Страница записей в порядке запроса без его лимита и сдвига, limit меньше единицы – единица
    package func page(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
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
    package var changes: AsyncStream<LogChange> {
        return self.pipeline.changes
    }
}
