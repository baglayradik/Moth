import Foundation
import Testing
@testable import MothCore

@Suite("LogTruncator")
struct LogTruncatorTests {
    // MARK: - Truncation

    @Test("Short entry stays unchanged")
    func shortEntryStaysUnchanged() {
        let entry = Fixtures.entry(
            message: String(repeating: "a", count: Constants.limit),
            payload: AnyLogPayload(LogValue.object(["k": LogValue.string("v")]))
        )

        #expect(LogTruncator(maxTextSize: Constants.limit).truncated(entry) == entry)
    }

    @Test("Oversized body is truncated to the limit with a suffix")
    func oversizedBodyIsTruncatedToLimit() throws {
        let body = String(repeating: "a", count: Constants.hugeBodySize)
        let entry = Fixtures.entry(network: Fixtures.networkFromFoundation(body: Data(body.utf8)))
        let truncator = LogTruncator(maxTextSize: Constants.limit)

        let result = try #require(truncator.truncated(entry).network?.response?.body)
        let suffix = "… [truncated \(body.utf8.count - Constants.limit) bytes]"
        #expect(result.hasSuffix(suffix))
        #expect(result.utf8.count == Constants.limit + suffix.utf8.count)
    }

    @Test("Oversized JSON body truncates only its long value and stays valid JSON")
    func oversizedJSONBodyTruncatesOnlyLongValue() throws {
        let long = String(repeating: "a", count: Constants.longTextLength)
        let body = #"{"id":7,"ok":true,"name":"short","log":"\#(long)"}"#
        let entry = Fixtures.entry(network: Fixtures.networkFromFoundation(body: Data(body.utf8)))

        let result = LogTruncator(maxTextSize: Constants.halfLimit).truncated(entry)
        let text = try #require(result.network?.response?.body)
        let json = try #require(
            try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]
        )

        #expect(json["id"] as? Int == 7)
        #expect(json["ok"] as? Bool == true)
        #expect(json["name"] as? String == "short")
        #expect((json["log"] as? String)?.hasSuffix("… [truncated 50 bytes]") == true)
    }

    @Test("Truncation keeps whole characters")
    func truncationKeepsWholeCharacters() {
        let entry = Fixtures.entry(message: String(repeating: "я", count: Constants.cyrillicCount))

        let result = LogTruncator(maxTextSize: Constants.tinyLimit).truncated(entry).message

        #expect(result == "яя… [truncated 16 bytes]")
    }

    @Test("Untouched fields stay equal")
    func untouchedFieldsStayEqual() {
        let longText = String(repeating: "b", count: Constants.longTextLength)
        let entry = Fixtures.entry(
            message: String(repeating: "a", count: Constants.longTextLength),
            payload: AnyLogPayload(LogValue.object([
                "short": LogValue.string("v"),
                "long": LogValue.string(longText),
            ]))
        )

        let result = LogTruncator(maxTextSize: Constants.halfLimit).truncated(entry)

        let leaves = result.payload?.value.stringLeaves ?? []
        #expect(leaves.contains("v"))
        #expect(leaves.contains { leaf in return leaf.hasSuffix("… [truncated 50 bytes]") })
        #expect(result.message.hasSuffix("… [truncated 50 bytes]"))
        #expect(result.id == entry.id)
        #expect(LogTruncator(maxTextSize: Constants.roomyLimit).truncated(entry) == entry)
    }

    @Test("Truncated network payload still decodes")
    func truncatedNetworkPayloadStillDecodes() throws {
        let body = String(repeating: "x", count: Constants.networkBodyLength)
        let entry = Fixtures.entry(network: Fixtures.network(body: body))

        let result = LogTruncator(maxTextSize: Constants.networkLimit).truncated(entry)

        #expect(result.payload?.kind == entry.payload?.kind)
        let resultBody = try #require(result.network).request.body
        #expect(resultBody?.hasSuffix("… [truncated 900 bytes]") == true)
    }
}

// MARK: - Constants

private extension LogTruncatorTests {
    enum Constants {
        /// Field size limit in bytes
        static let limit = 32 * 1024

        /// Size of a body that is certainly over the limit, in bytes
        static let hugeBodySize = 5 * 1024 * 1024

        /// Limit that fits two Cyrillic characters into the text
        static let tinyLimit = 5

        /// Number of Cyrillic characters in the truncated message
        static let cyrillicCount = 10

        /// Length of the long text in characters
        static let longTextLength = 100

        /// Limit half the length of the long text
        static let halfLimit = 50

        /// Limit at which the long text is not truncated
        static let roomyLimit = 500

        /// Length of the network entry body in characters
        static let networkBodyLength = 1000

        /// Limit at which the network entry body is truncated
        static let networkLimit = 100
    }
}
