import Foundation
import Testing
@testable import MothCore

/// Подделка записи, которая запоминает вызовы требований протокола
private final class FakeLogWriter: LogWriter {
    /// Запись из вызова log
    struct Entry: Equatable {
        /// Уровень записи
        let level: LogLevel

        /// Текст записи
        let message: String

        /// Категория записи
        let category: LogCategory

        /// Место вызова
        let source: LogSource
    }

    /// Записи из вызовов log
    let entries = Locked<[Entry]>([])

    /// Адреса запросов из вызовов network и networkDecodingFailed
    let requests = Locked<[URL?]>([])

    /// Запоминает запись
    func log(
        _ level: LogLevel,
        _ message: String,
        category: LogCategory,
        metadata: [String: String],
        payload: (any LogPayload)?,
        source: LogSource
    ) {
        let entry = Entry(level: level, message: message, category: category, source: source)

        self.entries.withLock { entries in
            entries.append(entry)
        }
    }

    /// Запоминает адрес запроса
    func network(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: (any Error)?,
        duration: TimeInterval?,
        serializationDuration: TimeInterval?,
        source: LogSource
    ) {
        self.requests.withLock { requests in
            requests.append(request.url)
        }
    }

    /// Запоминает адрес запроса
    func networkDecodingFailed(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: any Error,
        duration: TimeInterval?,
        source: LogSource
    ) {
        self.requests.withLock { requests in
            requests.append(request.url)
        }
    }
}

/// Тесты удобных методов LogWriter на подделке
struct LogWriterTests {
    /// Удобный метод передаёт уровень, текст, категорию и место вызова пользователя
    @Test("info на подделке → запись инфо с местом вызова в тесте")
    func infoForwardsCallerSource() {
        let writer: any LogWriter = FakeLogWriter()
        let line = #line + 1
        writer.info("Paid", category: Constants.payments)

        let entries = (writer as? FakeLogWriter)?.entries.withLock { entries in
            return entries
        }

        #expect(entries == [
            FakeLogWriter.Entry(
                level: LogLevel.info,
                message: "Paid",
                category: Constants.payments,
                source: LogSource(
                    file: #fileID,
                    function: "infoForwardsCallerSource()",
                    line: line
                )
            )
        ])
    }

    /// Уровни удобных методов совпадают с их названием
    @Test("debug, warning, error → записи своих уровней")
    func levelMethodsUseTheirLevels() {
        let fake = FakeLogWriter()
        let writer: any LogWriter = fake

        writer.debug("d")
        writer.warning("w")
        writer.error("e")

        let levels = fake.entries.withLock { entries in
            return entries.map(\.level)
        }

        #expect(levels == [LogLevel.debug, LogLevel.warning, LogLevel.error])
    }

    /// Сетевые удобные методы доходят до требований протокола
    @Test("network и networkDecodingFailed → два запроса в подделке")
    func networkMethodsReachRequirements() throws {
        let fake = FakeLogWriter()
        let writer: any LogWriter = fake
        let url = try #require(URL(string: "https://api.test/v1/pay"))
        let request = URLRequest(url: url)

        writer.network(request: request, response: nil, body: nil)
        writer.networkDecodingFailed(
            request: request,
            response: nil,
            body: nil,
            error: URLError(URLError.Code.cannotDecodeContentData)
        )

        let requests = fake.requests.withLock { requests in
            return requests
        }

        #expect(requests == [url, url])
    }
}

// MARK: - Константы

private extension LogWriterTests {
    enum Constants {
        /// Категория оплаты
        static let payments: LogCategory = "payments"
    }
}
