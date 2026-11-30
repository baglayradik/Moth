import Foundation
import Testing
@testable import MothCore

@Suite struct InMemoryLogStorageTests {
    // MARK: - Limit

    @Test("Entries over the limit evict the oldest ones")
    func limitEvictsOldestEntries() async throws {
        let storage = InMemoryLogStorage(limit: Constants.limit)
        let list = (0...Constants.limit).map { index in
            return Fixtures.entry(date: Date(timeIntervalSince1970: Double(index)))
        }

        await storage.append(list)
        let result = await storage.entries(matching: LogQuery())

        #expect(result.map { entry in return entry.id } == [list[2].id, list[1].id])
    }

    // MARK: - Export pages

    @Test("Export pages keep every surviving entry when the limit evicts between pages")
    func exportPagesKeepSurvivorsWhenLimitEvicts() async throws {
        let storage = InMemoryLogStorage(limit: Constants.pagedLimit)
        let entries = (0..<Constants.pagedEntryCount).map { index in
            return Fixtures.entry(message: "\(index)")
        }
        await storage.append(Array(entries.prefix(Constants.pagedLimit)))

        let first = await storage.page(
            matching: LogQuery(order: .oldestFirst),
            after: nil,
            limit: Constants.pageSize
        )
        await storage.append(Array(entries.dropFirst(Constants.pagedLimit)))
        var exported = first.entries
        var cursor = first.next

        while let after = cursor {
            let page = await storage.page(
                matching: LogQuery(order: .oldestFirst),
                after: after,
                limit: Constants.pageSize
            )
            exported += page.entries
            cursor = page.next
        }

        let survivors = await storage.entries(matching: LogQuery(order: .oldestFirst))

        #expect(exported.map(\.message) == entries.map(\.message))
        #expect(survivors == Array(entries.suffix(Constants.pagedLimit)))
    }
}

// MARK: - Constants

private extension InMemoryLogStorageTests {
    enum Constants {
        /// Entry limit of the storage under test
        static let limit = 2

        /// Entry limit of the storage for the page check
        static let pagedLimit = 10

        /// Export page size
        static let pageSize = 4

        /// Total entries written, the last three evict old ones between pages
        static let pagedEntryCount = 13
    }
}
