/// Статус сетевого обмена
public enum NetworkStatus: Hashable, Sendable {
    /// Ответ 2xx
    case success(code: Int)

    /// Ответ 3xx или 4xx
    case warning(code: Int)

    /// Ответ 5xx
    case serverError(code: Int)

    /// Сервер не ответил
    case noResponse

    /// Ответ не разобрался в модель
    case decodingFailure
}

// MARK: - Уровень лога

extension NetworkStatus {
    /// Уровень лога, который соответствует статусу
    public var level: LogLevel {
        switch self {
        case .success:
            return .info

        case .warning:
            return .warning

        case .serverError,
             .noResponse,
             .decodingFailure:
            return .error
        }
    }
}
