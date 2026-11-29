import Foundation

/// Чтение журнала, его очистка и выгрузка, его получают модули фич вместе с LogWriter или без него
public protocol LogReader: Sendable {
    /// Возвращает записи под запрос, включая поставленные в очередь до вызова, целиком в памяти
    func entries(matching query: LogQuery) async throws -> [LogEntry]

    /// Считает записи под фильтры запроса, включая поставленные в очередь до вызова
    func count(matching query: LogQuery) async throws -> Int

    /// Удаляет записи под фильтры запроса, включая поставленные в очередь до вызова
    func clear(matching query: LogQuery) async throws

    /// Выгружает записи под запрос от старых к новым
    func export(_ format: LogExportFormat, matching query: LogQuery) async throws -> Data
}

// MARK: - Весь журнал

extension LogReader {
    /// Возвращает все записи журнала целиком в памяти
    public func entries() async throws -> [LogEntry] {
        return try await self.entries(matching: LogQuery())
    }

    /// Считает все записи журнала
    public func count() async throws -> Int {
        return try await self.count(matching: LogQuery())
    }

    /// Удаляет все записи журнала
    public func clear() async throws {
        try await self.clear(matching: LogQuery())
    }

    /// Выгружает весь журнал от старых записей к новым
    public func export(_ format: LogExportFormat) async throws -> Data {
        return try await self.export(format, matching: LogQuery())
    }
}
