import Foundation
import Testing
@testable import MothCore

struct LogMaskerTests {
    /// Маскировщик с ключами phone и token
    private let masker = LogMasker(
        masking: Moth.Masking(keys: [Constants.phoneKey, Constants.tokenKey])
    )

    // MARK: - JSON и метаданные

    @Test("Metadata value under a masked key is masked ignoring key case")
    func metadataValueByKeyIsMasked() {
        let entry = Fixtures.entry(metadata: ["Phone": Constants.phone, "screen": "pay"])

        let masked = self.masker.mask(entry)

        #expect(masked.metadata == ["Phone": Constants.maskedPhone, "screen": "pay"])
    }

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
        let entry = Fixtures.entry(metadata: [Constants.tokenKey: "***Qwerty123"])

        let masked = self.masker.mask(entry)

        #expect(masked.metadata == [Constants.tokenKey: "***23"])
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
        let entry = Fixtures.entry(
            metadata: [Constants.tokenKey: Constants.token],
            network: network
        )

        let once = self.masker.mask(entry)
        let twice = self.masker.mask(once)

        #expect(twice == once)
    }

    // MARK: - URL, формы и заголовки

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

// MARK: - Вспомогательные методы

private extension LogMaskerTests {
    /// Запрос сетевой записи после маскирования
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

// MARK: - Константы

private extension LogMaskerTests {
    enum Constants {
        /// Телефон, который маскируется
        static let phone = Fixtures.Constants.phone

        /// Телефон после маскирования
        static let maskedPhone = Fixtures.Constants.maskedPhone

        /// Ключ, значение которого маскируется как телефон
        static let phoneKey = "phone"

        /// Ключ, значение которого маскируется как токен
        static let tokenKey = "token"

        /// Токен, который маскируется
        static let token = "abcdef"

        /// Значение заголовка авторизации
        static let bearer = "Bearer abcdef"

        /// Тип содержимого формы
        static let formContentType = "application/x-www-form-urlencoded"

        /// Параметр с телефоном
        static let phoneQuery = "phone=\(Constants.phone)"

        /// Свободный текст с телефоном, который не похож на форму
        static let phoneText = "call \(Constants.phoneQuery) now"

        /// Адрес, к которому дописывается query
        static let pathURL = "https://api.test/p"

        /// Адрес без маскируемых параметров
        static let unrelatedURL = "https://api.test/p?a=%20b&x=1"
    }
}
