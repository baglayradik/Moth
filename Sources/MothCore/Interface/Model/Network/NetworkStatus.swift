/// Status of a network exchange
public enum NetworkStatus: Hashable, Sendable {
    /// 2xx response
    case success(code: Int)

    /// 3xx or 4xx response
    case warning(code: Int)

    /// 5xx or any other unexpected response code
    case serverError(code: Int)

    /// No response from the server
    case noResponse

    /// Response failed to decode into a model
    case decodingFailure
}

// MARK: - Уровень лога

extension NetworkStatus {
    /// Log level that matches the status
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
