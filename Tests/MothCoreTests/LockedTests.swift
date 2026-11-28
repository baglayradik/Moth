import Testing
@testable import MothCore

/// Проверки блокировки состояния Locked
struct LockedTests {
    /// Одновременные инкременты из многих задач не теряются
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

    /// Результат замыкания возвращается вызывающему
    @Test("Замыкание возвращает значение → withLock отдаёт его")
    func lockedReturnsBodyResult() {
        let locked = Locked(Constants.initialValue)

        let result = locked.withLock { value in
            return value * 2
        }

        #expect(result == Constants.initialValue * 2)
    }
}

// MARK: - Константы

private extension LockedTests {
    enum Constants {
        /// Число параллельных инкрементов
        static let incrementCount = 10_000

        /// Начальное значение для проверки результата замыкания
        static let initialValue = 21
    }
}
