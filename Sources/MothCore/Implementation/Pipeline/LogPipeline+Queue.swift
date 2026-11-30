import Foundation

extension LogPipeline {
    /// Queue of entry drafts and commands, a command runs after all entries enqueued before it
    struct Queue: Sendable {
        /// Pending drafts starting at index head
        private var drafts: [Draft] = []

        /// Index of the first pending draft, the space before it is freed on compaction
        private var head = Int.zero

        /// Commands in order with the number of entries enqueued before each
        private var commands: [(command: Command, entriesBefore: Int)] = []

        /// Number of entries enqueued in total
        private var enqueuedCount = Int.zero

        /// Number of entries taken or dropped in total
        private var takenCount = Int.zero

        /// Number of entries dropped since the last report
        private var droppedCount = Int.zero

        /// Enqueues an entry draft, beyond the limit drops the oldest pending one
        mutating func append(_ draft: @escaping Draft, limit: Int) {
            self.drafts.append(draft)
            self.enqueuedCount += 1

            guard self.drafts.count - self.head > limit else {
                return
            }

            self.head += 1
            self.takenCount += 1
            self.droppedCount += 1
            self.compactIfNeeded()
        }

        /// Enqueues a command after all entries already enqueued
        mutating func append(_ command: Command) {
            self.commands.append((command: command, entriesBefore: self.enqueuedCount))
        }

        /// Next work: a batch of entries, a drop report or a command, nil without work
        mutating func next(batchLimit: Int) -> Work? {
            let waiting = self.drafts.count - self.head
            let beforeCommand = (self.commands.first?.entriesBefore ?? self.enqueuedCount)
                - self.takenCount
            let count = min(waiting, beforeCommand, batchLimit)

            if count > .zero {
                let batch = Array(self.drafts[self.head..<(self.head + count)])
                self.head += count
                self.takenCount += count
                self.compactIfNeeded()

                return Work.entries(batch)
            }

            // The report goes before the command so a barrier after an overflow already sees it
            if self.droppedCount > .zero {
                let dropped = self.droppedCount
                self.droppedCount = .zero

                return Work.dropped(dropped)
            }

            guard self.commands.isEmpty == false else {
                return nil
            }

            return Work.command(self.commands.removeFirst().command)
        }

        /// Takes all commands that nobody will run
        mutating func removeAllCommands() -> [Command] {
            let commands = self.commands.map { item in return item.command }
            self.commands.removeAll()

            return commands
        }
    }

    /// Work for the queue consumer
    enum Work: Sendable {
        /// Batch of entry drafts
        case entries([Draft])

        /// Report of the number of dropped entries
        case dropped(Int)

        /// Control command
        case command(Command)
    }

    /// Entry draft whose heavy parts are built by the queue consumer
    typealias Draft = @Sendable () -> LogEntry
}

// MARK: - Compaction

private extension LogPipeline.Queue {
    /// Frees the space of taken drafts once it exceeds half of the array
    mutating func compactIfNeeded() {
        guard self.head > self.drafts.count / 2 else {
            return
        }

        self.drafts.removeFirst(self.head)
        self.head = .zero
    }
}
