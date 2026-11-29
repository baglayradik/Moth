import Foundation

extension NetworkRecord {
    /// Received response
    public struct Response: Hashable, Codable, Sendable {
        /// HTTP status code
        public let statusCode: Int

        /// Response headers
        public let headers: [String: String]

        /// Response body as text
        public let body: String?

        /// Why the response failed to decode into a model
        public let decodingError: String?

        /// Creates a response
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
