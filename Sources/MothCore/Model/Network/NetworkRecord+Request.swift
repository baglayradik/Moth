import Foundation

extension NetworkRecord {
    /// Отправленный запрос
    public struct Request: Hashable, Codable, Sendable {
        /// Полный адрес запроса
        public let url: String

        /// HTTP-метод
        public let method: String

        /// Заголовки запроса
        public let headers: [String: String]

        /// Тело запроса текстом
        public let body: String?

        /// Создаёт модель из готовых значений
        public init(
            url: String,
            method: String,
            headers: [String: String],
            body: String?
        ) {
            self.url = url
            self.method = method
            self.headers = headers
            self.body = body
        }

        /// Создаёт запрос из URLRequest
        init(_ request: URLRequest) {
            self.url = request.url?.absoluteString ?? String()
            // У URLRequest метод по умолчанию GET, String? здесь только из-за типа свойства
            self.method = request.httpMethod ?? Constants.defaultMethod
            self.headers = request.allHTTPHeaderFields ?? [:]
            self.body = NetworkRecord.text(request.httpBody)
        }
    }
}

// MARK: - Константы

private extension NetworkRecord.Request {
    enum Constants {
        /// Метод URLRequest по умолчанию
        static let defaultMethod = "GET"
    }
}
