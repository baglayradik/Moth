import Foundation

/// Полезная нагрузка сетевой записи: запрос, ответ, ошибка и длительности
public struct NetworkRecord: LogPayload {
    /// Идентификатор вида нагрузки
    public static let kind = "network"

    /// Отправленный запрос
    public let request: Request

    /// Полученный ответ
    public let response: Response?

    /// Транспортная ошибка, которая завершила обмен
    public let failure: Failure?

    /// Длительность обмена в сети в секундах
    public let duration: TimeInterval?

    /// Длительность разбора ответа в секундах
    public let serializationDuration: TimeInterval?

    /// Создаёт запись из готовых моделей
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

    /// Статус обмена по ошибке разбора и коду ответа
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
