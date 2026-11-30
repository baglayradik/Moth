@testable import MothCore

/// Sink that collects received entries for checks in tests
final class StubSink: LogSink {
    /// Destination whose setting the pipeline uses to decide whether to pass the entry
    let output: LogOutput

    /// Received entries in order of receipt
    private let received = Locked<[LogEntry]>([])

    /// Creates a sink with the given destination
    init(output: LogOutput = .storage) {
        self.output = output
    }

    /// Stores the received entry
    func receive(_ entry: LogEntry) {
        self.received.withLock { entries in
            entries.append(entry)
        }
    }

    /// Received entries
    var entries: [LogEntry] {
        return self.received.withLock { entries in
            return entries
        }
    }
}
