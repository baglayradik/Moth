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

    /// Creates a record from Foundation types and already described errors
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

    /// Status by response code and decoding error, also used before the record is built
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

// MARK: - Bodies

extension NetworkRecord {
    /// Body as UTF-8 text, a size placeholder for binary data, nil for an empty body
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

// MARK: - Constants

private extension NetworkRecord {
    enum Constants {
        /// Success status codes
        static let successStatusCodes = 200..<300

        /// Redirect and client error status codes
        static let warningStatusCodes = 300..<500

        /// Opening of the binary body placeholder
        static let binaryPrefix = "<binary: "

        /// Closing of the binary body placeholder
        static let binarySuffix = " bytes>"
    }
}
