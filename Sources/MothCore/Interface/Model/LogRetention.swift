import Foundation

/// Лимиты, которые определяют, как долго хранятся записи лога
public struct LogRetention: Hashable, Sendable {
    /// Лимиты по умолчанию: записи не старше 7 дней и база не больше 50 МБ
    public static let defaultLimits = LogRetention(
        maxAge: Constants.defaultMaxAge,
        maxSize: Constants.defaultMaxSize
    )

    /// Максимальный возраст записи в секундах
    public let maxAge: TimeInterval?

    /// Максимальный размер сохранённого лога в байтах
    public let maxSize: Int?

    /// Создаёт лимиты хранения, nil значит без ограничения
    public init(maxAge: TimeInterval? = nil, maxSize: Int? = nil) {
        self.maxAge = maxAge
        self.maxSize = maxSize
    }
}

// MARK: - Константы

private extension LogRetention {
    enum Constants {
        /// Возраст записи по умолчанию, 7 дней в секундах
        static let defaultMaxAge: TimeInterval = 7 * 24 * 60 * 60

        /// Размер базы по умолчанию, 50 МБ в байтах
        static let defaultMaxSize = 50 * 1024 * 1024
    }
}
