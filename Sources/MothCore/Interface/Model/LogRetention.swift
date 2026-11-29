import Foundation

/// Limits on how long log entries are kept
public struct LogRetention: Hashable, Sendable {
    /// Default limits: entries up to 7 days old and a database up to 50 MB
    public static let defaultLimits = LogRetention(
        maxAge: Constants.defaultMaxAge,
        maxSize: Constants.defaultMaxSize
    )

    /// Maximum age of an entry in seconds
    public let maxAge: TimeInterval?

    /// Maximum size of the stored log in bytes
    public let maxSize: Int?

    /// Creates retention limits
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
