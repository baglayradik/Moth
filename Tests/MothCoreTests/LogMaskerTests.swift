import Foundation
import Testing
@testable import MothCore

struct LogMaskerTests {
    /// Masker with the phone and token keys
    private let masker = LogMasker(
        masking: Moth.Masking(keys: [Constants.phoneKey, Constants.tokenKey])
    )

    // MARK: - JSON and metadata

    @Test("Masked keys inside arrays of JSON objects are masked")
    func nestedJSONInArraysIsMasked() throws {
        let request = try self.masked(body: #"{"items":[{"phone":"79991234567"}]}"#)

        #expect(request.body == #"{"items":[{"phone":"***67"}]}"#)
    }

    @Test("Top level JSON array is masked")
    func topLevelJSONArrayIsMasked() throws {
        let request = try self.masked(body: #"[{"token":"abcdef"}]"#)

        #expect(request.body == #"[{"token":"***ef"}]"#)
    }

    @Test("Object under a masked key is replaced with asterisks")
    func objectUnderMaskedKeyIsReplaced() throws {
        let request = try self.masked(body: #"{"phone":{"a":1}}"#)

        #expect(request.body == #"{"phone":"***"}"#)
    }

    @Test("Number and boolean under a masked key are masked as strings")
    func numberAndBooleanUnderMaskedKeyAreMasked() throws {
        let request = try self.masked(body: #"{"phone":79991234567,"token":true}"#)

        #expect(request.body == #"{"phone":"***67","token":"***ue"}"#)
    }

    @Test("Masked key deep inside nested objects is masked")
    func deepNestedKeyIsMasked() throws {
        let request = try self.masked(body: #"{"a":{"b":{"c":{"token":"abcdef"}}}}"#)

        #expect(request.body == #"{"a":{"b":{"c":{"token":"***ef"}}}}"#)
    }

    @Test("Unmasked strings, numbers, booleans and null keep their JSON form")
    func unmaskedScalarsAreKept() throws {
        let body = #"{"b":false,"d":1.5,"i":-42,"n":null,"s":"a/b \"q\"","t":true,"z":[0,"x"]}"#

        let request = try self.masked(body: body)

        #expect(request.body == body)
    }

    @Test("Body that only looks like JSON stays byte identical")
    func invalidJSONBodyIsUntouched() throws {
        let body = #"{"phone":"79991234567""#

        #expect(try self.masked(body: body).body == body)
    }

    @Test("Plain text body and messages are untouched")
    func plainTextBodyAndMessageAreUntouched() {
        let entry = Fixtures.entry(
            message: Constants.phoneQuery,
            network: Fixtures.network(body: Constants.phoneText)
        )

        let masked = self.masker.mask(entry)

        #expect(masked == entry)
    }

    @Test("Value shorter than two characters keeps all characters")
    func shortValueIsMasked() {
        #expect(LogMasker.maskedValue("a") == "***a")
        #expect(LogMasker.maskedValue(String()) == "***")
    }

    @Test("Long value starting with asterisks is still masked")
    func valueStartingWithStarsIsStillMasked() {
        let entry = Fixtures.entry(
            payload: AnyLogPayload(
                LogValue.object([Constants.tokenKey: LogValue.string("***Qwerty123")])
            )
        )

        let masked = self.masker.mask(entry)

        let expected = LogValue.object([Constants.tokenKey: LogValue.string("***23")])
        #expect(masked.payload?.value == expected)
    }

    @Test("Masking a masked entry changes nothing")
    func maskingIsIdempotent() {
        let network = Fixtures.network(
            url: "\(Constants.pathURL)?\(Constants.phoneQuery)",
            headers: [
                "Authorization": Constants.bearer,
                "Content-Type": Constants.formContentType
            ],
            body: "\(Constants.phoneQuery)&x=1",
            responseBody: #"{"phone":{"a":1},"token":12}"#
        )
        let entry = Fixtures.entry(network: network)

        let once = self.masker.mask(entry)
        let twice = self.masker.mask(once)

        #expect(twice == once)
    }

    // MARK: - URL, forms and headers

    @Test("Query parameter is masked in URL and in cURL")
    func queryParameterIsMasked() throws {
        let source = Fixtures.network(url: "\(Constants.pathURL)?phone=\(Constants.phone)&x=1")
        let entry = Fixtures.entry(network: source)

        let network = try #require(self.masker.mask(entry).network)

        let expectedURL = "\(Constants.pathURL)?phone=\(Constants.maskedPhone)&x=1"
        #expect(network.request.url == expectedURL)
        #expect(network.cURL.contains("phone=\(Constants.maskedPhone)&x=1"))
    }

    @Test("URL without masked parameters stays byte identical")
    func unrelatedURLIsUntouched() throws {
        let request = try self.masked(url: Constants.unrelatedURL)

        #expect(request.url == Constants.unrelatedURL)
    }

    @Test("Form body is masked and other pairs stay identical")
    func formBodyIsMasked() throws {
        let request = try self.masked(
            body: "a=%20b&phone=\(Constants.phone)&x=1",
            headers: ["content-type": "\(Constants.formContentType); charset=utf-8"]
        )

        #expect(request.body == "a=%20b&phone=\(Constants.maskedPhone)&x=1")
    }

    @Test("Form body without Content-Type is masked")
    func formBodyWithoutContentTypeIsMasked() throws {
        let masker = LogMasker(masking: Moth.Masking(keys: ["password"]))
        let network = Fixtures.network(body: "login=a&password=secret")

        let masked = try #require(masker.mask(Fixtures.entry(network: network)).network)

        #expect(masked.request.body == "login=a&password=***et")
    }

    @Test("Form response is masked by its own Content-Type")
    func formResponseIsMasked() throws {
        let network = Fixtures.network(
            responseHeaders: ["Content-Type": Constants.formContentType],
            responseBody: "\(Constants.tokenKey)=\(Constants.token)&x=1"
        )

        let masked = try #require(self.masker.mask(Fixtures.entry(network: network)).network)

        #expect(masked.response?.body == "\(Constants.tokenKey)=***ef&x=1")
    }

    @Test("Plain text with equals and spaces is not treated as form")
    func plainTextWithEqualsAndSpacesIsNotTreatedAsForm() throws {
        #expect(try self.masked(body: "a = b c").body == "a = b c")
        #expect(try self.masked(body: Constants.phoneText).body == Constants.phoneText)
    }

    @Test("Sensitive headers are masked in request and response ignoring case")
    func sensitiveHeadersAreMaskedCaseInsensitive() throws {
        let network = Fixtures.network(
            headers: ["Authorization": Constants.bearer, "Accept": "*/*"],
            responseHeaders: ["Set-Cookie": "sid=12345"]
        )

        let result = try #require(self.masker.mask(Fixtures.entry(network: network)).network)

        #expect(result.request.headers == ["Authorization": "***ef", "Accept": "*/*"])
        #expect(result.response?.headers == ["Set-Cookie": "***45"])
    }
}

// MARK: - Helpers

private extension LogMaskerTests {
    /// Network entry request after masking
    func masked(
        body: String? = nil,
        url: String = Fixtures.Constants.baseURLString,
        headers: [String: String] = [:]
    ) throws -> NetworkRecord.Request {
        let network = Fixtures.network(url: url, headers: headers, body: body)
        let entry = Fixtures.entry(network: network)
        let masked = try #require(self.masker.mask(entry).network)

        return masked.request
    }
}

// MARK: - Constants

private extension LogMaskerTests {
    enum Constants {
        /// Phone that gets masked
        static let phone = Fixtures.Constants.phone

        /// Phone after masking
        static let maskedPhone = Fixtures.Constants.maskedPhone

        /// Key whose value is masked as a phone
        static let phoneKey = "phone"

        /// Key whose value is masked as a token
        static let tokenKey = "token"

        /// Token that gets masked
        static let token = "abcdef"

        /// Authorization header value
        static let bearer = "Bearer abcdef"

        /// Form content type
        static let formContentType = "application/x-www-form-urlencoded"

        /// Parameter with a phone
        static let phoneQuery = "phone=\(Constants.phone)"

        /// Free text with a phone that does not look like a form
        static let phoneText = "call \(Constants.phoneQuery) now"

        /// URL the query is appended to
        static let pathURL = "https://api.test/p"

        /// URL without masked parameters
        static let unrelatedURL = "https://api.test/p?a=%20b&x=1"
    }
}
