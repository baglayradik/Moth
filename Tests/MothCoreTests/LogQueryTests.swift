import Foundation
import Testing
@testable import MothCore

@Suite struct LogQueryTests {
    // MARK: - Query text

    @Test("Blank text normalizes to nil")
    func blankTextNormalizesToNil() {
        #expect(LogQuery(text: "  \n").normalizedText == nil)
        #expect(LogQuery(text: " AbC ").normalizedText == "abc")
    }

    @Test("Search text includes network bodies and failure message")
    func searchTextIncludesNetworkParts() {
        let record = Fixtures.network(
            statusCode: 500,
            url: "https://X.test/",
            body: "ReqBody",
            responseBody: "RespBody",
            failure: NetworkRecord.Failure(domain: "d", code: 1, message: "Boom")
        )

        let text = LogQuery.searchText(of: Fixtures.entry(message: "M", network: record))

        for part in ["m", "https://x.test/", "reqbody", "respbody", "boom"] {
            #expect(text.contains(part))
        }
    }

    // MARK: - Order

    @Test("Applying a query with equal dates is stable")
    func applyingIsStableForEqualDates() {
        let list = (0..<Constants.entryCount).map { index in
            return Fixtures.entry(message: "\(index)")
        }

        let result = list.applying(LogQuery(order: .oldestFirst))

        #expect(result == list)
    }
}

// MARK: - Constants

private extension LogQueryTests {
    enum Constants {
        /// Number of entries with the same date checked for stable order
        static let entryCount = 20
    }
}
