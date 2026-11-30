import Testing
@testable import MothCore

/// Tests of Locked state locking
struct LockedTests {
    /// Concurrent increments from many tasks are not lost
    @Test("Одновременные инкременты → итог равен числу инкрементов")
    func lockedSerializesConcurrentIncrements() async {
        let locked = Locked(Int.zero)

        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<Constants.incrementCount {
                group.addTask {
                    locked.withLock { count in
                        count += 1
                    }
                }
            }
        }

        #expect(locked.withLock { count in return count } == Constants.incrementCount)
    }

    /// Closure result is returned to the caller
    @Test("Замыкание возвращает значение → withLock отдаёт его")
    func lockedReturnsBodyResult() {
        let locked = Locked(Constants.initialValue)

        let result = locked.withLock { value in
            return value * 2
        }

        #expect(result == Constants.initialValue * 2)
    }
}

// MARK: - Constants

private extension LockedTests {
    enum Constants {
        /// Number of parallel increments
        static let incrementCount = 10_000

        /// Initial value for checking the closure result
        static let initialValue = 21
    }
}
