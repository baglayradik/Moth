import Foundation
import Testing
@testable import MothCore

struct NetworkRecordTests {
    // MARK: - Статус

    @Test("Status follows the status code", arguments: [
        (200, NetworkStatus.success(code: 200)),
        (299, .success(code: 299)),
        (301, .warning(code: 301)),
        (404, .warning(code: 404)),
        (500, .serverError(code: 500)),
        (0, .noResponse),
        (-1009, .noResponse)
    ])
    func statusFollowsStatusCode(code: Int, status: NetworkStatus) {
        #expect(Fixtures.network(statusCode: code).status == status)
    }

    @Test("Missing response is no response")
    func missingResponseIsNoResponse() {
        #expect(Fixtures.network(statusCode: nil).status == .noResponse)
    }

    @Test("Decoding failure wins over status code")
    func decodingFailureWins() {
        let record = Fixtures.network(statusCode: 200, decodingError: "keyNotFound(amount)")

        #expect(record.status == .decodingFailure)
    }

    @Test("Status level is info, warning or error")
    func statusLevel() {
        let statuses = [NetworkStatus.serverError(code: 500), .noResponse, .decodingFailure]

        #expect(NetworkStatus.success(code: 200).level == .info)
        #expect(NetworkStatus.warning(code: 404).level == .warning)
        #expect(statuses.allSatisfy { status in return status.level == .error })
    }

    // MARK: - Тело и ошибка

    @Test("Binary body is stored as placeholder")
    func binaryBodyIsStoredAsPlaceholder() {
        let record = Fixtures.networkFromFoundation(body: Constants.binaryBody)

        #expect(record.response?.body == "<binary: 3 bytes>")
    }

    @Test("Empty body is nil")
    func emptyBodyIsNil() {
        let record = Fixtures.networkFromFoundation(body: Data())

        #expect(record.response?.body == nil)
    }

    @Test("UTF-8 body is stored as string")
    func utf8BodyIsStoredAsString() {
        let record = Fixtures.networkFromFoundation(body: Data("ok".utf8))

        #expect(record.response?.body == "ok")
    }

    @Test("Error becomes failure with domain and code")
    func errorBecomesFailure() {
        let record = Fixtures.networkFromFoundation(
            response: nil,
            error: URLError(.notConnectedToInternet)
        )

        #expect(record.failure == NetworkRecord.Failure(
            domain: NSURLErrorDomain,
            code: -1009,
            message: URLError(.notConnectedToInternet).localizedDescription
        ))
    }

    // MARK: - Запрос и cURL

    @Test("Request without method defaults to GET")
    func requestWithoutMethodDefaultsToGet() {
        let record = Fixtures.networkFromFoundation()

        #expect(record.request.method == "GET")
    }

    @Test("cURL contains method, sorted headers and quoted body")
    func cURLFormat() {
        let record = Fixtures.network(
            method: "POST",
            url: "\(Fixtures.Constants.payURLString)?x=1",
            headers: ["B": "2", "A": "1"],
            body: #"{"a":"it's"}"#
        )

        let expected = "curl -X POST '\(Fixtures.Constants.payURLString)?x=1' -H 'A: 1' -H 'B: 2' "
            + #"-d '{"a":"it'\''s"}'"#

        #expect(record.cURL == expected)
    }

    @Test("cURL without body has no data flag")
    func cURLWithoutBodyHasNoDataFlag() {
        let record = Fixtures.network()

        #expect(record.cURL == "curl -X GET '\(Fixtures.Constants.baseURLString)'")
    }

    @Test("cURL quotes unusual method")
    func cURLQuotesUnusualMethod() {
        let record = Fixtures.network(method: "x'; rm -rf ~")

        let expected = "curl -X 'x'\\''; rm -rf ~' '\(Fixtures.Constants.baseURLString)'"

        #expect(record.cURL == expected)
    }

    @Test("Decoding error keeps the failing field and marks the status")
    func decodingErrorKeepsFailingField() {
        let context = DecodingError.Context(codingPath: [], debugDescription: "No value")
        let error = DecodingError.keyNotFound(
            Fixtures.Key(stringValue: Constants.failingField),
            context
        )
        let record = NetworkRecord(
            request: URLRequest(url: Fixtures.Constants.baseURL),
            response: Fixtures.okResponse,
            body: nil,
            failure: nil,
            decodingError: NetworkRecord.Response.decodingErrorText(error),
            duration: nil,
            serializationDuration: nil
        )

        #expect(record.response?.decodingError?.contains(Constants.failingField) == true)
        #expect(record.status == .decodingFailure)
    }
}

// MARK: - Константы

private extension NetworkRecordTests {
    enum Constants {
        /// Тело, которое не читается как UTF-8
        static let binaryBody = Data([0xFF, 0xFE, 0x00])

        /// Поле, на котором падает декодирование
        static let failingField = "amount"
    }
}
