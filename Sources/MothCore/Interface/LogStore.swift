import Foundation

/// Журнал для просмотра: чтение, очистка, выгрузка и настройки, его получает просмотрщик
public protocol LogStore: Sendable {
    /// Идентификатор текущего запуска приложения
    var launchID: UUID { get }

    /// Порог медленного запроса в секундах, всегда конечный и больше нуля
    var slowRequestThreshold: TimeInterval { get }

    /// Часовой пояс из конфигурации, действует, пока на устройстве не выбран другой
    var configuredTimeZone: TimeZone { get }

    /// Возвращает записи под запрос, включая поставленные в очередь до вызова
    func entries(matching query: LogQuery) async throws -> [LogEntry]

    /// Страница записей в порядке запроса без его лимита и сдвига, limit меньше единицы – единица
    func page(
        matching query: LogQuery,
        after cursor: LogCursor?,
        limit: Int
    ) async throws -> LogPage

    /// Считает записи под фильтры запроса, включая поставленные в очередь до вызова
    func count(matching query: LogQuery) async throws -> Int

    /// Сводка под фильтры запроса без лимита, сдвига и порядка, интервалов не больше bucketCount
    func summary(matching query: LogQuery, bucketCount: Int) async throws -> LogSummary

    /// Запуски приложения от новых к старым
    func launches() async throws -> [LogLaunch]

    /// Новый поток изменений журнала, медленный подписчик хранит только 100 последних событий
    var changes: AsyncStream<LogChange> { get }

    /// Удаляет записи под фильтры запроса, включая поставленные в очередь до вызова
    func clear(matching query: LogQuery) async throws

    /// Выгружает записи под запрос от старых к новым
    func export(_ format: LogExportFormat, matching query: LogQuery) async throws -> Data

    /// Возвращает, включён ли вывод для категории
    func isEnabled(_ output: LogOutput, for category: LogCategory) -> Bool

    /// Включает или выключает вывод для категории и сохраняет настройку
    func setEnabled(_ isEnabled: Bool, output: LogOutput, for category: LogCategory)

    /// Действующие лимиты хранения: выбранные на устройстве или из конфигурации
    var retention: LogRetention { get }

    /// Сохраняет лимиты хранения на устройстве и сразу удаляет записи сверх них
    func setRetention(_ retention: LogRetention) async

    /// Занятый журналом размер в байтах, nil – размер не считается или журнал недоступен
    func storageSize() async -> Int?

    /// Сохраняет часовой пояс времени записей на устройстве
    func setTimeZone(_ timeZone: TimeZone)
    
    /// Часовой пояс времени записей: выбранный на устройстве или из конфигурации
    var timeZone: TimeZone { get }
    
    /// Встроенные, сконфигурированные и сохранённые категории
    var categories: [LogCategory] { get }
}

// MARK: - Значения по умолчанию

extension LogStore {
    /// Возвращает все записи, включая поставленные в очередь до вызова
    public func entries() async throws -> [LogEntry] {
        return try await self.entries(matching: LogQuery())
    }

    /// Первая страница записей под запрос, по умолчанию 100 записей всего журнала
    public func page(
        matching query: LogQuery = LogQuery(),
        limit: Int = 100
    ) async throws -> LogPage {
        return try await self.page(matching: query, after: nil, limit: limit)
    }

    /// Считает все записи, включая поставленные в очередь до вызова
    public func count() async throws -> Int {
        return try await self.count(matching: LogQuery())
    }

    /// Сводка под фильтры запроса, по умолчанию всего журнала, не больше 60 интервалов
    public func summary(matching query: LogQuery = LogQuery()) async throws -> LogSummary {
        return try await self.summary(matching: query, bucketCount: Constants.bucketCount)
    }

    /// Сводка всего журнала, интервалов не больше bucketCount
    public func summary(bucketCount: Int) async throws -> LogSummary {
        return try await self.summary(matching: LogQuery(), bucketCount: bucketCount)
    }

    /// Удаляет все записи, включая поставленные в очередь до вызова
    public func clear() async throws {
        try await self.clear(matching: LogQuery())
    }

    /// Выгружает весь журнал от старых записей к новым
    public func export(_ format: LogExportFormat) async throws -> Data {
        return try await self.export(format, matching: LogQuery())
    }
}

// MARK: - Константы

private enum Constants {
    /// Наибольшее число интервалов сводки по умолчанию
    static let bucketCount = 60
}
