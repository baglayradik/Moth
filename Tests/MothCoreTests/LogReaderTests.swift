import Foundation
import Testing
@testable import MothCore

/// Reader stub that records the queries passed to the protocol requirements
private final class StubLogReader: LogReader {
    /// Queries from calls in order
    let queries = Locked<[LogQuery]>([])

    /// Records the query and returns an empty result
    func entries(matching query: LogQuery) async throws -> [LogEntry] {
        self.remember(query)

        return []
    }

    /// Records the query and returns zero
    func count(matching query: LogQuery) async throws -> Int {
        self.remember(query)

        return .zero
    }

    /// Records the query
    func clear(matching query: LogQuery) async throws {
        self.remember(query)
    }

    /// Records the query and returns empty data
    func export(_ format: LogExportFormat, matching query: LogQuery) async throws -> Data {
        self.remember(query)

        return Data()
    }

    /// Appends the query to the list
    private func remember(_ query: LogQuery) {
        self.queries.withLock { queries in
            queries.append(query)
        }
    }
}

/// Tests of LogReader shorthands on a stub
struct LogReaderTests {
    /// Shorthands without a query pass a whole-log query to the requirements
    @Test("entries, count, clear и export без запроса → четыре запроса всего журнала")
    func shortcutsQueryWholeJournal() async throws {
        let stub = StubLogReader()
        let reader: any LogReader = stub

        _ = try await reader.entries()
        _ = try await reader.count()
        try await reader.clear()
        _ = try await reader.export(.html)

        let queries = stub.queries.withLock { queries in
            return queries
        }

        #expect(queries == Array(repeating: LogQuery(), count: 4))
    }
}
