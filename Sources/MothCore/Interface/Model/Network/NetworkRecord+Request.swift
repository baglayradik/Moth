import Foundation

extension NetworkRecord {
    /// Sent request
    public struct Request: Hashable, Codable, Sendable {
        /// Full URL of the request
        public let url: String

        /// HTTP method
        public let method: String

        /// Request headers
        public let headers: [String: String]

        /// Request body as text
        public let body: String?

        /// Creates a request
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

        /// Creates a request from a URLRequest
        init(_ request: URLRequest) {
            self.url = request.url?.absoluteString ?? String()
            // URLRequest defaults to GET, the optional comes only from the property type
            self.method = request.httpMethod ?? Constants.defaultMethod
            self.headers = request.allHTTPHeaderFields ?? [:]
            self.body = NetworkRecord.text(request.httpBody)
        }
    }
}

// MARK: - Constants

private extension NetworkRecord.Request {
    enum Constants {
        /// Default URLRequest method
        static let defaultMethod = "GET"
    }
}
