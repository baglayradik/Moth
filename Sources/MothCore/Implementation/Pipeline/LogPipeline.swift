import Foundation

/// Single-consumer write queue that collects, masks, truncates and hands out entries in batches
final class LogPipeline: Sendable {
    /// Maximum number of pending entries, the oldest ones are dropped beyond it
    static let backlogLimit = 10_000

    /// Entry storage
    private let storage: any LogStorage

    /// Sinks that receive entries
    private let sinks: [any LogSink]

    /// Masker built from the masking rules, nil without rules
    private let masker: LogMasker?

    /// Whether storage keeps the original entry instead of the masked one
    private let storesUnmasked: Bool

    /// Truncation of oversized fields
    private let truncator: LogTruncator

    /// Per-category output settings
    private let settings: CategorySettings

    /// Retention limits, changed at runtime from settings
    private let retention: Locked<LogRetention>

    /// Current time for retention limits and the drop report date
    private let now: @Sendable () -> Date

    /// Launch identifier for the drop report
    private let launchID: UUID

    /// Entry drafts and commands taken by the single consumer
    private let queue = Locked(Queue())

    /// Signals to the consumer that the queue has work
    private let wakeups: AsyncStream<Void>.Continuation

    /// Number of entries stored since launch, drives periodic retention cleanup
    private let storedCount = Locked(0)

    /// `changes` subscribers by identifier
    private let subscribers = Locked<[UUID: AsyncStream<LogChange>.Continuation]>([:])

    /// Starts the queue consumer, the first command is a retention cleanup
    init(
        storage: any LogStorage,
        sinks: [any LogSink],
        masking: Moth.Masking?,
        truncator: LogTruncator,
        settings: CategorySettings,
        retention: LogRetention,
        now: @escaping @Sendable () -> Date,
        launchID: UUID
    ) {
        // Signals coalesce into one, the consumer takes everything accumulated at once
        let (stream, wakeups) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))

        self.storage = storage
        self.sinks = sinks
        self.masker = masking.map { masking in return LogMasker(masking: masking) }
        self.storesUnmasked = masking?.storesUnmasked == true
        self.truncator = truncator
        self.settings = settings
        self.retention = Locked(retention)
        self.now = now
        self.launchID = launchID
        self.wakeups = wakeups

        self.startConsumer(of: stream)
        self.enqueueCommand(Command.applyRetention)
    }

    deinit {
        self.wakeups.finish()
        self.queue
            .withLock { queue in return queue.removeAllCommands() }
            .forEach(LogPipeline.resumeUnhandled)
        
        self.currentSubscribers().forEach { subscriber in subscriber.finish() }
    }

    /// Enqueues an entry draft and returns immediately
    func enqueue(_ draft: @escaping Draft) {
        self.queue.withLock { queue in
            queue.append(draft, limit: LogPipeline.backlogLimit)
        }

        self.wakeups.yield()
    }

    /// Waits until the consumer handles the entries and commands enqueued before the call
    func waitForQueue() async {
        await withCheckedContinuation { continuation in
            self.enqueueCommand(Command.barrier(continuation))
        }
    }

    /// Retention limits in effect
    var currentRetention: LogRetention {
        return self.retention.withLock { retention in return retention }
    }

    /// Changes retention limits and waits for cleanup after the commands enqueued before the call
    func setRetention(_ retention: LogRetention) async {
        self.retention.withLock { current in
            current = retention
        }

        self.enqueueCommand(Command.applyRetention)
        await self.waitForQueue()
    }

    /// Removes entries matching the filters after earlier commands and notifies subscribers
    func clear(matching query: LogQuery) async throws {
        try await withCheckedThrowingContinuation { continuation in
            self.enqueueCommand(Command.clear(query, continuation))
        }
    }

    /// New stream of journal changes, each access gets its own subscriber
    var changes: AsyncStream<LogChange> {
        let (stream, continuation) = AsyncStream<LogChange>.makeStream(
            bufferingPolicy: .bufferingNewest(Constants.changesBufferLimit)
        )
        
        let id = UUID()

        self.subscribers.withLock { subscribers in
            subscribers[id] = continuation
        }

        continuation.onTermination = { [weak self] _ in
            self?.subscribers.withLock { subscribers in
                subscribers[id] = nil
            }
        }

        return stream
    }

    /// Sends a change to all subscribers
    func notify(_ change: LogChange) {
        self.currentSubscribers().forEach { subscriber in subscriber.yield(change) }
    }
}

// MARK: - Queue

private extension LogPipeline {
    /// Starts the single queue consumer, it finishes once the pipeline is released
    func startConsumer(of wakeups: AsyncStream<Void>) {
        Task { [weak self] in
            for await _ in wakeups {
                guard let pipeline = self else {
                    return
                }

                await pipeline.drainQueue()
            }
        }
    }

    /// Enqueues a command after the entries already enqueued
    func enqueueCommand(_ command: Command) {
        self.queue.withLock { queue in
            queue.append(command)
        }

        self.wakeups.yield()
    }

    /// Runs queued work until the queue is empty
    func drainQueue() async {
        while let work = self.nextWork() {
            switch work {
            case let .entries(drafts):
                await self.process(drafts.map { draft in return draft() })

            case let .dropped(count):
                await self.process([self.droppedEntry(count: count)])

            case let .command(command):
                await self.handle(command)
            }
        }
    }

    /// Next work item from the queue
    func nextWork() -> Work? {
        return self.queue.withLock { queue in
            return queue.next(batchLimit: Constants.batchLimit)
        }
    }

    /// Runs one queue command
    func handle(_ command: Command) async {
        switch command {
        case .applyRetention:
            await self.applyRetention()

        case let .barrier(continuation):
            continuation.resume()

        case let .clear(query, continuation):
            await self.removeEntries(matching: query, resuming: continuation)
        }
    }

    /// Resumes the waiter of a command that nobody will run
    static func resumeUnhandled(_ command: Command) {
        switch command {
        case .applyRetention:
            return

        case let .barrier(continuation):
            continuation.resume()

        case let .clear(_, continuation):
            continuation.resume(throwing: CancellationError())
        }
    }

    /// Removes entries matching the filters, notifies subscribers and resumes the caller
    func removeEntries(
        matching query: LogQuery,
        resuming continuation: CheckedContinuation<Void, any Error>
    ) async {
        do {
            try await self.storage.remove(matching: query)
        } catch {
            continuation.resume(throwing: error)

            return
        }

        self.notify(.cleared(query))
        continuation.resume()
    }

    /// Snapshot of subscribers so the lock is not held while sending
    func currentSubscribers() -> [AsyncStream<LogChange>.Continuation] {
        return self.subscribers.withLock { subscribers in
            return Array(subscribers.values)
        }
    }
}

// MARK: - Entry processing

private extension LogPipeline {
    /// Masks and truncates entries, sends them to sinks and stores them in one batch
    func process(_ entries: [LogEntry]) async {
        let stored = entries.compactMap { entry -> LogEntry? in
            let outgoing = self.truncatedIfNeeded(self.masker?.mask(entry) ?? entry)

            // Sinks go first so that storing and retention cleanup do not delay the console
            self.send(outgoing)

            guard self.settings.isEnabled(.storage, for: entry.category) else {
                return nil
            }

            return self.storedVersion(of: entry, outgoing: outgoing)
        }

        await self.store(stored)
    }

    /// Entry reporting how many entries were dropped from the overflowing queue
    func droppedEntry(count: Int) -> LogEntry {
        return LogEntry(
            date: self.now(),
            launchID: self.launchID,
            level: .warning,
            category: .general,
            message: Constants.droppedPrefix + String(count) + Constants.droppedSuffix,
            source: LogSource(file: #fileID, function: #function, line: #line)
        )
    }

    /// Sends the entry to the sinks whose output is enabled for its category
    func send(_ entry: LogEntry) {
        for sink in self.sinks where self.settings.isEnabled(sink.output, for: entry.category) {
            sink.receive(entry)
        }
    }

    /// Truncates the entry only if it has text over the limit
    func truncatedIfNeeded(_ entry: LogEntry) -> LogEntry {
        guard self.truncator.isOversized(entry) else {
            return entry
        }

        return self.truncator.truncated(entry)
    }

    /// Entry version for storage, the original only with storesUnmasked and no truncation
    func storedVersion(of entry: LogEntry, outgoing: LogEntry) -> LogEntry {
        let keepsOriginal =
            self.storesUnmasked &&
            self.truncator.isOversized(entry) == false

        return keepsOriginal ? entry : outgoing
    }

    /// Stores entries in one transaction, notifies subscribers and counts them for cleanup
    func store(_ entries: [LogEntry]) async {
        guard entries.isEmpty == false else {
            return
        }

        let stored: [LogEntry]

        do {
            try await self.storage.append(entries)
            stored = entries
        } catch {
            // One entry that fails to store must not lose the whole batch
            stored = await self.storeOneByOne(entries)
        }

        stored.forEach { entry in self.notify(.appended(entry)) }
        await self.countStoredEntries(stored.count)
    }

    /// Stores entries one at a time and returns the stored ones
    func storeOneByOne(_ entries: [LogEntry]) async -> [LogEntry] {
        var stored: [LogEntry] = []

        for entry in entries {
            do {
                try await self.storage.append([entry])
                stored.append(entry)
            } catch {
                // The logger has nowhere to report a storage error, so the entry is lost
                continue
            }
        }

        return stored
    }

    /// Counts stored entries and runs retention cleanup once per interval
    func countStoredEntries(_ count: Int) async {
        let (before, after) = self.storedCount.withLock { stored in
            let before = stored
            stored += count

            return (before, stored)
        }

        let interval = Constants.retentionInterval

        guard after / interval > before / interval else {
            return
        }

        await self.applyRetention()
    }

    /// Removes entries beyond retention limits, the error is swallowed
    func applyRetention() async {
        try? await self.storage.applyRetention(self.currentRetention, now: self.now())
    }
}

// MARK: - Commands

extension LogPipeline {
    /// Write queue command
    enum Command: Sendable {
        /// Retention cleanup
        case applyRetention

        /// Barrier, the continuation resumes after all commands before it
        case barrier(CheckedContinuation<Void, Never>)

        /// Clearing of entries matching the filters, the continuation resumes after removal
        case clear(LogQuery, CheckedContinuation<Void, any Error>)
    }
}

// MARK: - Constants

private extension LogPipeline {
    enum Constants {
        /// Number of latest changes kept for a slow subscriber
        static let changesBufferLimit = 100

        /// Number of stored entries between retention cleanups
        static let retentionInterval = 500

        /// Maximum number of entries in one storage batch
        static let batchLimit = 200

        /// Start of the dropped entries message
        static let droppedPrefix = "Dropped "

        /// End of the dropped entries message
        static let droppedSuffix = " log entries"
    }
}
