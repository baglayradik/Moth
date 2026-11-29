import Foundation
import Testing
@testable import MothCore

/// Подделка чтения, которая запоминает запросы требований протокола
private final class FakeLogReader: LogReader {
    /// Запросы из вызовов по порядку
    let queries = Locked<[LogQuery]>([])

    /// Запоминает запрос и возвращает пустую выборку
    func entries(matching query: LogQuery) async throws -> [LogEntry] {
        self.remember(query)

        return []
    }

    /// Запоминает запрос и возвращает ноль
    func count(matching query: LogQuery) async throws -> Int {
        self.remember(query)

        return .zero
    }

    /// Запоминает запрос
    func clear(matching query: LogQuery) async throws {
        self.remember(query)
    }

    /// Запоминает запрос и возвращает пустые данные
    func export(_ format: LogExportFormat, matching query: LogQuery) async throws -> Data {
        self.remember(query)

        return Data()
    }

    /// Добавляет запрос в список
    private func remember(_ query: LogQuery) {
        self.queries.withLock { queries in
            queries.append(query)
        }
    }
}

/// Тесты сокращений LogReader на подделке
struct LogReaderTests {
    /// Сокращения без запроса передают требованиям запрос всего журнала
    @Test("entries, count, clear и export без запроса → четыре запроса всего журнала")
    func shortcutsQueryWholeJournal() async throws {
        let fake = FakeLogReader()
        let reader: any LogReader = fake

        _ = try await reader.entries()
        _ = try await reader.count()
        try await reader.clear()
        _ = try await reader.export(.html)

        let queries = fake.queries.withLock { queries in
            return queries
        }

        #expect(queries == Array(repeating: LogQuery(), count: 4))
    }
}
