import Foundation
@testable import MothCore

/// Shared factories and constants for test data
enum Fixtures {
    /// Entry with fixed identifiers and date, used to verify the JSON from the file
    static let fixedEntry = Fixtures.entry(
        level: .warning,
        category: "payments",
        message: "Payment failed",
        date: Date(timeIntervalSince1970: Constants.fixedEntryTimestamp),
        id: Constants.entryID,
        launchID: Constants.launchID
    )

    /// Server response with status 200 for the base URL
    static let okResponse = HTTPURLResponse(
        url: Constants.baseURL,
        statusCode: 200,
        httpVersion: nil,
        headerFields: nil
    )

    /// Payload with a phone under the phone key
    static func phonePayload(_ phone: String) -> LogValue {
        return LogValue.object(["phone": LogValue.string(phone)])
    }

    /// Creates a log entry, unspecified fields use defaults
    static func entry(
        level: LogLevel = .info,
        category: LogCategory = .general,
        message: String = "Message",
        date: Date = Constants.baseDate,
        id: UUID = UUID(),
        launchID: UUID = Constants.launchID,
        payload: AnyLogPayload? = nil,
        network: NetworkRecord? = nil
    ) -> LogEntry {
        return LogEntry(
            id: id,
            date: date,
            launchID: launchID,
            level: level,
            category: category,
            message: message,
            source: LogSource(file: "App/Pay.swift", function: "pay()", line: 42),
            payload: payload ?? network.map { network in return AnyLogPayload(network) }
        )
    }

    /// Creates a network entry, nil status code means an exchange without a response
    static func network(
        statusCode: Int? = 200,
        decodingError: String? = nil,
        method: String = "GET",
        url: String = Constants.baseURLString,
        headers: [String: String] = [:],
        body: String? = nil,
        responseHeaders: [String: String] = [:],
        responseBody: String? = nil,
        failure: NetworkRecord.Failure? = nil,
        duration: TimeInterval? = nil
    ) -> NetworkRecord {
        let response = statusCode.map { statusCode in
            return NetworkRecord.Response(
                statusCode: statusCode,
                headers: responseHeaders,
                body: responseBody,
                decodingError: decodingError
            )
        }

        return NetworkRecord(
            request: NetworkRecord.Request(url: url, method: method, headers: headers, body: body),
            response: response,
            failure: failure,
            duration: duration,
            serializationDuration: nil
        )
    }

    /// Creates a network entry from Foundation objects
    static func networkFromFoundation(
        body: Data? = nil,
        response: HTTPURLResponse? = Fixtures.okResponse,
        error: (any Error)? = nil
    ) -> NetworkRecord {
        return NetworkRecord(
            request: URLRequest(url: Constants.baseURL),
            response: response,
            body: body,
            failure: error.map(NetworkRecord.Failure.init),
            decodingError: nil,
            duration: nil,
            serializationDuration: nil
        )
    }

    /// Reads a file from the Fixtures directory
    static func data(_ name: String) throws -> Data {
        guard
            let url = Bundle.module.url(
                forResource: name,
                withExtension: nil,
                subdirectory: Constants.directory
            )
        else {
            throw CocoaError(.fileNoSuchFile)
        }

        return try Data(contentsOf: url)
    }

    /// Reads a text file from the Fixtures directory
    static func text(_ name: String) throws -> String {
        return String(decoding: try Fixtures.data(name), as: UTF8.self)
    }

    /// Coding key with an arbitrary name for decoding errors in tests
    struct Key: CodingKey {
        /// Key name
        var stringValue: String

        /// Key has no integer value
        var intValue: Int? {
            return nil
        }

        /// Creates a key from a name
        init(stringValue: String) {
            self.stringValue = stringValue
        }

        /// Integer keys are not supported
        init?(intValue: Int) {
            return nil
        }
    }
}

// MARK: - Constants

extension Fixtures {
    enum Constants {
        /// Directory with fixture files in the test resources
        static let directory = "Fixtures"

        /// Base URL of the test API
        static let baseURLString = "https://api.test/"

        /// Base URL of the test API as a URL
        static let baseURL = URL(string: Constants.baseURLString)!

        /// Payment URL without a query
        static let payURLString = "https://api.test/v1/pay"

        /// Payment URL as a URL
        static let payURL = URL(string: Constants.payURLString)!

        /// Phone that the tests mask
        static let phone = "79991234567"

        /// Phone after masking
        static let maskedPhone = "***67"

        /// Point in time entry dates are counted from
        static let baseTimestamp: TimeInterval = 1_700_000_000

        /// Default entry date
        static let baseDate = Date(timeIntervalSince1970: Constants.baseTimestamp)

        /// Fixed entry point in time with fractional seconds
        static let fixedEntryTimestamp: TimeInterval = 1_700_000_000.123

        /// Fixed entry identifier
        static let entryID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

        /// Default launch identifier
        static let launchID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    }
}
