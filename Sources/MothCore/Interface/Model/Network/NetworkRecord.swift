import Foundation

/// Payload of a network entry: request, response, failure and durations
public struct NetworkRecord: LogPayload {
    /// Name of the payload kind
    public static let kind = "network"

    /// Sent request
    public let request: Request

    /// Received response
    public let response: Response?

    /// Error that ended the exchange
    public let failure: Failure?

    /// Network exchange duration in seconds
    public let duration: TimeInterval?

    /// Response parsing duration in seconds
    public let serializationDuration: TimeInterval?

    /// Creates a network record
    public init(
        request: Request,
        response: Response?,
        failure: Failure?,
        duration: TimeInterval?,
        serializationDuration: TimeInterval?
    ) {
        self.request = request
        self.response = response
        self.failure = failure
        self.duration = duration
        self.serializationDuration = serializationDuration
    }

    /// Создаёт запись из типов Foundation и уже описанных ошибок
    init(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        failure: Failure?,
        decodingError: String?,
        duration: TimeInterval?,
        serializationDuration: TimeInterval?
    ) {
        self.request = Request(request)
        self.response = response.map { response in
            return Response(response, body: body, decodingError: decodingError)
        }
        self.failure = failure
        self.duration = duration
        self.serializationDuration = serializationDuration
    }

    /// Status of the exchange, derived from the response
    public var status: NetworkStatus {
        return NetworkRecord.status(
            statusCode: self.response?.statusCode,
            hasDecodingError: self.response?.decodingError != nil
        )
    }

    /// Статус обмена по коду ответа и наличию ошибки разбора, без ответа код nil
    static func status(statusCode: Int?, hasDecodingError: Bool) -> NetworkStatus {
        if hasDecodingError {
            return .decodingFailure
        }

        guard let code = statusCode, code > .zero else {
            return .noResponse
        }

        switch code {
        case Constants.successStatusCodes:
            return .success(code: code)

        case Constants.warningStatusCodes:
            return .warning(code: code)

        default:
            return .serverError(code: code)
        }
    }

}

// MARK: - Тела

extension NetworkRecord {
    /// Текст тела в UTF-8, у бинарных данных заглушка с размером, у пустого тела nil
    static func text(_ data: Data?) -> String? {
        guard let data, data.isEmpty == false else {
            return nil
        }

        guard let text = String(data: data, encoding: .utf8) else {
            return Constants.binaryPrefix + String(data.count) + Constants.binarySuffix
        }

        return text
    }
}

// MARK: - Константы

private extension NetworkRecord {
    enum Constants {
        /// Коды успешного ответа
        static let successStatusCodes = 200..<300

        /// Коды перенаправления и ошибки клиента
        static let warningStatusCodes = 300..<500

        /// Начало заглушки бинарного тела
        static let binaryPrefix = "<binary: "

        /// Конец заглушки бинарного тела
        static let binarySuffix = " bytes>"
    }
}
