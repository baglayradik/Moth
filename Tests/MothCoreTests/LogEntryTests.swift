import Foundation
import Testing
@testable import MothCore

struct LogEntryTests {
    // MARK: - Levels and categories

    @Test("Levels are ordered from debug to error")
    func levelsAreOrdered() {
        #expect(LogLevel.debug < .info && LogLevel.info < .warning && LogLevel.warning < .error)
    }

    @Test("Warning and error levels are problems, others are not")
    func problemFollowsLevel() {
        #expect(Fixtures.entry(level: .debug).isProblem == false)
        #expect(Fixtures.entry(level: .info).isProblem == false)
        #expect(Fixtures.entry(level: .warning).isProblem)
        #expect(Fixtures.entry(level: .error).isProblem)
    }

    @Test("Custom category is created from a string literal")
    func customCategoryFromLiteral() {
        let payments: LogCategory = "payments"

        #expect(payments.rawValue == "payments")
    }

    @Test("Category hue matches template algorithm")
    func categoryHueMatchesTemplateAlgorithm() {
        #expect(LogCategory(rawValue: "a").hue == 190)
        #expect(LogCategory(rawValue: "é").hue == 326)
        #expect(LogCategory(rawValue: "🐛").hue == 320)
    }

    // MARK: - JSON format

    @Test("Entry encodes to the v1 fixture")
    func entryEncodesToFixture() throws {
        let encoded = try JSONEncoder.moth().encode(Fixtures.fixedEntry)
        let expected = try Fixtures.data(Constants.entryFixture)

        #expect(try JSONDecoder().decode(LogValue.self, from: encoded)
            == JSONDecoder().decode(LogValue.self, from: expected))
    }

    @Test("Entry decodes from the v1 fixture")
    func entryDecodesFromFixture() throws {
        let data = try Fixtures.data(Constants.entryFixture)

        let decoded = try JSONDecoder.moth().decode(LogEntry.self, from: data)

        #expect(decoded == Fixtures.fixedEntry)
    }

    @Test("Entry with a newer format version fails to decode")
    func newerVersionFailsToDecode() {
        let data = Data(Constants.newerVersionJSON.utf8)

        #expect(throws: DecodingError.self) {
            try JSONDecoder.moth().decode(LogEntry.self, from: data)
        }
    }
}

// MARK: - Constants

private extension LogEntryTests {
    enum Constants {
        /// File with an entry in the first format version
        static let entryFixture = "entry-v1.json"

        /// Entry with a format version newer than supported
        static let newerVersionJSON = #"{"version":2}"#
    }
}
