import Foundation
import Testing
@testable import MothCore

struct LogPipelineTests {
    // MARK: - Overflow

    @Test("Overflowing backlog drops oldest and reports it")
    func overflowingBacklogDropsOldestAndReportsIt() async throws {
        let storage = StubStorage(blocksFirstAppend: true)
        let pipeline = LogPipeline.stub(storage: storage)

        pipeline.enqueue { return Fixtures.entry(message: Constants.blockedMessage) }

        while await storage.isAppendBlocked == false {
            await Task.yield()
        }

        for index in 0..<(LogPipeline.Constants.backlogLimit + Constants.overflow) {
            pipeline.enqueue { return Fixtures.entry(message: String(index)) }
        }

        await storage.unblock()
        await pipeline.waitForQueue()

        let stored = await storage.stored
        let report = try #require(stored.last)
        #expect(stored.count == LogPipeline.Constants.backlogLimit + 2)
        #expect(stored.first?.message == Constants.blockedMessage)
        #expect(stored.dropFirst().first?.message == String(Constants.overflow))
        #expect(report.message == "Dropped \(Constants.overflow) log entries")
        #expect(report.level == .warning)
        #expect(report.category == .general)
    }

    // MARK: - Retention limits

    @Test("Retention counter starts over after each cleanup")
    func retentionCounterStartsOverAfterCleanup() async {
        let storage = StubStorage()
        let pipeline = LogPipeline.stub(storage: storage)
        await pipeline.waitForQueue()
        let initial = await storage.retentionCount

        await pipeline.enqueue(count: LogPipeline.Constants.retentionInterval + 1)
        let afterFirst = await storage.retentionCount
        await pipeline.enqueue(count: LogPipeline.Constants.retentionInterval - 1)

        // Extra entry beyond the interval does not carry over to the next count
        #expect(afterFirst == initial + 1)
        #expect(await storage.retentionCount == afterFirst)
    }
}

// MARK: - Helpers

private extension LogPipeline {
    /// Enqueues count entries and waits for them to be saved
    func enqueue(count: Int) async {
        for index in 0..<count {
            self.enqueue { return Fixtures.entry(message: String(index)) }
        }

        await self.waitForQueue()
    }

    /// Pipeline without sinks or masking on top of the given storage
    static func stub(storage: any LogStorage) -> LogPipeline {
        let settings = CategorySettings(
            suiteName: "moth.tests.\(UUID())",
            configuredCategories: [],
            isConsoleEnabledByDefault: false
        )

        return LogPipeline(
            storage: storage,
            sinks: [],
            masking: nil,
            truncator: LogTruncator(maxTextSize: Moth.Configuration.Constants.maxTextSize),
            settings: settings,
            retention: LogRetention(),
            now: { return Date() },
            launchID: Fixtures.Constants.launchID
        )
    }
}

// MARK: - Constants

private extension LogPipelineTests {
    enum Constants {
        /// Message of the entry whose saving is delayed
        static let blockedMessage = "blocked"

        /// Number of entries that do not fit into the queue
        static let overflow = 3
    }
}
