import Foundation
import os

/// Часы, время которых тест двигает вручную
final class FakeClock: Sendable {
    /// Текущее время часов
    private let current: OSAllocatedUnfairLock<Date>

    /// Создаёт часы с заданным начальным временем
    init(start: Date) {
        self.current = OSAllocatedUnfairLock(initialState: start)
    }

    /// Текущее время часов
    var now: Date {
        return self.current.withLock { date in
            return date
        }
    }

    /// Сдвигает время вперёд на интервал
    func advance(by interval: TimeInterval) {
        self.current.withLock { date in
            date = date.addingTimeInterval(interval)
        }
    }
}
