import Foundation
@testable import MothCore

/// Clock whose time the test moves manually
final class StubClock: Sendable {
    /// Current clock time
    private let current: Locked<Date>

    /// Creates a clock with the given start time
    init(start: Date) {
        self.current = Locked(start)
    }

    /// Current clock time
    var now: Date {
        return self.current.withLock { date in
            return date
        }
    }

    /// Moves the time forward by the interval
    func advance(by interval: TimeInterval) {
        self.current.withLock { date in
            date = date.addingTimeInterval(interval)
        }
    }
}
