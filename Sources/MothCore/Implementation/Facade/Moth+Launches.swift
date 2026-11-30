import Foundation

// MARK: - Запуски

extension Moth {
    /// Все запуски приложения от новых к старым, без учёта фильтров
    package func launches() async throws -> [LogLaunch] {
        await self.pipeline.waitForQueue()

        let entries = try await self.launchEntries(of: nil)

        return entries.reversed().map { entry in
            return LogLaunch(
                id: entry.launchID,
                date: entry.date,
                info: LaunchInfo.info(of: entry) ?? [:]
            )
        }
    }
}
