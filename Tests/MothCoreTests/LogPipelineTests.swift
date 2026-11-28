import Foundation
import Testing
@testable import MothCore

struct LogPipelineTests {
    // MARK: - Переполнение

    @Test("Overflowing backlog drops oldest and reports it")
    func overflowingBacklogDropsOldestAndReportsIt() async throws {
        let storage = FakeStorage(blocksFirstAppend: true)
        let pipeline = LogPipeline.fake(storage: storage)

        pipeline.enqueue { return Fixtures.entry(message: Constants.blockedMessage) }

        while await storage.isAppendBlocked == false {
            await Task.yield()
        }

        for index in 0..<(LogPipeline.backlogLimit + Constants.overflow) {
            pipeline.enqueue { return Fixtures.entry(message: String(index)) }
        }

        await storage.unblock()
        await pipeline.waitForQueue()

        let stored = await storage.stored
        let report = try #require(stored.last)
        #expect(stored.count == LogPipeline.backlogLimit + 2)
        #expect(stored.first?.message == Constants.blockedMessage)
        #expect(stored.dropFirst().first?.message == String(Constants.overflow))
        #expect(report.message == "Dropped \(Constants.overflow) log entries")
        #expect(report.level == .warning)
        #expect(report.category == .general)
    }
}

// MARK: - Вспомогательные методы

private extension LogPipeline {
    /// Конвейер без получателей и маскирования поверх заданного хранилища
    static func fake(storage: any LogStorage) -> LogPipeline {
        let settings = CategorySettings(
            suiteName: "moth.tests.\(UUID())",
            configuredCategories: [],
            isConsoleEnabledByDefault: false
        )

        return LogPipeline(
            storage: storage,
            sinks: [],
            masking: nil,
            truncator: LogTruncator(maxFieldSize: Moth.Configuration.defaultMaxFieldSize),
            settings: settings,
            retention: Moth.Retention(),
            now: { return Date() },
            launchID: Fixtures.Constants.launchID
        )
    }
}

// MARK: - Константы

private extension LogPipelineTests {
    enum Constants {
        /// Сообщение записи, сохранение которой задерживается
        static let blockedMessage = "blocked"

        /// Сколько записей не помещается в очередь
        static let overflow = 3
    }
}
