import Foundation

extension NetworkRecord {
    /// Транспортная ошибка, которая завершила обмен
    public struct Failure: Hashable, Codable, Sendable {
        /// Домен ошибки, например NSURLErrorDomain
        public let domain: String

        /// Код ошибки внутри домена
        public let code: Int

        /// Описание ошибки для человека
        public let message: String

        /// Создаёт модель из готовых значений
        public init(domain: String, code: Int, message: String) {
            self.domain = domain
            self.code = code
            self.message = message
        }

        /// Создаёт описание ошибки из домена и кода NSError
        init(_ error: any Error) {
            let nsError = error as NSError

            self.domain = nsError.domain
            self.code = nsError.code
            self.message = error.localizedDescription
        }
    }
}
