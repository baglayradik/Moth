import Foundation

/// State behind a lock, available since iOS 15
final class Locked<State: Sendable>: @unchecked Sendable {
    /// Lock that guards the state
    private let lock = NSLock()

    /// Guarded state
    private var state: State

    /// Creates a lock with the initial state
    init(_ state: State) {
        self.state = state
    }

    /// Runs the closure on the state under the lock and returns its result
    func withLock<T>(_ body: (inout State) throws -> T) rethrows -> T {
        self.lock.lock()
        defer { self.lock.unlock() }

        return try body(&self.state)
    }
}
