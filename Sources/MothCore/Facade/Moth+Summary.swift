// MARK: - Сводка

extension Moth {
    /// Сводка под фильтры запроса без лимита, сдвига и порядка, интервалов не больше bucketCount
    public func summary(
        matching query: LogQuery = LogQuery(),
        bucketCount: Int = 60
    ) async throws -> LogSummary {
        await self.pipeline.waitForQueue()

        return try await self.storage.summary(
            matching: query,
            bucketCount: Swift.max(bucketCount, 1),
            slowThreshold: self.slowRequestThreshold
        )
    }
}
