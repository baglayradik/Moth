import Foundation

extension NetworkRecord {
    /// Error that ended the exchange
    public struct Failure: Hashable, Codable, Sendable {
        /// Error domain, such as NSURLErrorDomain
        public let domain: String

        /// Error code within the domain
        public let code: Int

        /// Human-readable description of the error
        public let message: String

        /// Creates a failure
        public init(domain: String, code: Int, message: String) {
            self.domain = domain
            self.code = code
            self.message = message
        }

        /// Creates a failure from the NSError domain and code of an error
        init(_ error: any Error) {
            let nsError = error as NSError

            self.domain = nsError.domain
            self.code = nsError.code
            self.message = error.localizedDescription
        }
    }
}
