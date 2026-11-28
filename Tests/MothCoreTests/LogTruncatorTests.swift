import Foundation
import Testing
@testable import MothCore

@Suite("LogTruncator")
struct LogTruncatorTests {
    // MARK: - Обрезка

    @Test("Short entry is not oversized")
    func shortEntryIsNotOversized() {
        let entry = Fixtures.entry(
            message: String(repeating: "a", count: Constants.limit),
            metadata: ["k": "v"]
        )

        #expect(LogTruncator(maxFieldSize: Constants.limit).isOversized(entry) == false)
    }

    @Test("Oversized body is truncated to the limit with a suffix")
    func oversizedBodyIsTruncatedToLimit() throws {
        let body = String(repeating: "a", count: Constants.hugeBodySize)
        let entry = Fixtures.entry(network: Fixtures.networkFromFoundation(body: Data(body.utf8)))
        let truncator = LogTruncator(maxFieldSize: Constants.limit)

        let isOversized = truncator.isOversized(entry)
        let result = try #require(truncator.truncated(entry).network?.response?.body)
        let suffix = "… [truncated \(body.utf8.count - Constants.limit) bytes]"
        #expect(isOversized)
        #expect(result.hasSuffix(suffix))
        #expect(result.utf8.count == Constants.limit + suffix.utf8.count)
    }

    @Test("Truncation keeps whole characters")
    func truncationKeepsWholeCharacters() {
        let entry = Fixtures.entry(message: String(repeating: "я", count: Constants.cyrillicCount))

        let result = LogTruncator(maxFieldSize: Constants.tinyLimit).truncated(entry).message

        #expect(result == "яя… [truncated 16 bytes]")
    }

    @Test("Untouched fields stay equal")
    func untouchedFieldsStayEqual() {
        let longText = String(repeating: "b", count: Constants.longTextLength)
        let entry = Fixtures.entry(
            message: String(repeating: "a", count: Constants.longTextLength),
            metadata: ["short": "v", "long": longText]
        )

        let result = LogTruncator(maxFieldSize: Constants.halfLimit).truncated(entry)

        #expect(result.metadata["short"] == "v")
        #expect(result.metadata["long"]?.hasSuffix("… [truncated 50 bytes]") == true)
        #expect(result.message.hasSuffix("… [truncated 50 bytes]"))
        #expect(result.id == entry.id)
        #expect(LogTruncator(maxFieldSize: Constants.roomyLimit).truncated(entry) == entry)
    }

    @Test("Truncated network payload still decodes")
    func truncatedNetworkPayloadStillDecodes() throws {
        let body = String(repeating: "x", count: Constants.networkBodyLength)
        let entry = Fixtures.entry(network: Fixtures.network(body: body))

        let result = LogTruncator(maxFieldSize: Constants.networkLimit).truncated(entry)

        #expect(result.payload?.kind == entry.payload?.kind)
        let resultBody = try #require(result.network).request.body
        #expect(resultBody?.hasSuffix("… [truncated 900 bytes]") == true)
    }
}

// MARK: - Константы

private extension LogTruncatorTests {
    enum Constants {
        /// Лимит размера поля в байтах
        static let limit = 32 * 1024

        /// Размер тела, которое заведомо больше лимита, в байтах
        static let hugeBodySize = 5 * 1024 * 1024

        /// Лимит, при котором в текст помещается два символа кириллицы
        static let tinyLimit = 5

        /// Сколько символов кириллицы в обрезаемом сообщении
        static let cyrillicCount = 10

        /// Длина длинного текста в символах
        static let longTextLength = 100

        /// Лимит, вдвое меньший длинного текста
        static let halfLimit = 50

        /// Лимит, при котором длинный текст не обрезается
        static let roomyLimit = 500

        /// Длина тела сетевой записи в символах
        static let networkBodyLength = 1000

        /// Лимит, при котором тело сетевой записи обрезается
        static let networkLimit = 100
    }
}
