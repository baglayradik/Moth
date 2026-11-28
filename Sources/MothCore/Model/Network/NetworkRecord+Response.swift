import Foundation

extension NetworkRecord {
    /// Полученный ответ
    public struct Response: Hashable, Codable, Sendable {
        /// HTTP-код ответа
        public let statusCode: Int

        /// Заголовки ответа
        public let headers: [String: String]

        /// Тело ответа текстом
        public let body: String?

        /// Почему ответ не разобрался в модель
        public let decodingError: String?

        /// Создаёт модель из готовых значений
        public init(
            statusCode: Int,
            headers: [String: String],
            body: String?,
            decodingError: String? = nil
        ) {
            self.statusCode = statusCode
            self.headers = headers
            self.body = body
            self.decodingError = decodingError
        }

        /// Создаёт ответ из HTTPURLResponse, тела ответа и описания ошибки разбора
        init(_ response: HTTPURLResponse, body: Data?, decodingError: String?) {
            var headers = [String: String]()

            for (name, value) in response.allHeaderFields {
                headers[String(describing: name)] = String(describing: value)
            }

            self.statusCode = response.statusCode
            self.headers = headers
            self.body = NetworkRecord.text(body)
            self.decodingError = decodingError
        }

        /// Описание ошибки разбора, в отличие от localizedDescription оно сохраняет путь к полю
        static func decodingErrorText(_ error: any Error) -> String {
            return String(describing: error)
        }
    }
}
