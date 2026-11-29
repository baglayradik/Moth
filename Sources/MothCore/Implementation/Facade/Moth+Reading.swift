// MARK: - Чтение

extension Moth: LogReader, LogStore {
    /// Returns entries matching the query, including ones queued before the call
    public func entries(matching query: LogQuery) async throws -> [LogEntry] {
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

    /// Counts entries matching the query filters, including ones queued before the call
    public func count(matching query: LogQuery) async throws -> Int {
        await self.pipeline.waitForQueue()

        return try await self.storage.count(matching: query)
    }

    /// Deletes entries matching the query filters, including ones queued before the call
    public func clear(matching query: LogQuery) async throws {
        try await self.pipeline.clear(matching: query)
    }

    /// Новый поток изменений журнала, медленный подписчик хранит только 100 последних событий
    package var changes: AsyncStream<LogChange> {
        return self.pipeline.changes
    }
}
