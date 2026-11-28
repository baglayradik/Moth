import Foundation

/// Состояние под блокировкой, доступная с iOS 15
final class Locked<State: Sendable>: @unchecked Sendable {
    /// Блокировка, защищающая состояние
    private let lock = NSLock()

    /// Защищаемое состояние
    private var state: State

    /// Создаёт блокировку с начальным состоянием
    init(_ state: State) {
        self.state = state
    }

    /// Выполняет замыкание над состоянием под блокировкой и возвращает его результат
    func withLock<T>(_ body: (inout State) throws -> T) rethrows -> T {
        self.lock.lock()
        defer { self.lock.unlock() }

        return try body(&self.state)
    }
}
