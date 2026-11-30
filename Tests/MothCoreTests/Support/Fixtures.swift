import Foundation
@testable import MothCore

/// Общие фабрики и константы тестовых данных
enum Fixtures {
    /// Запись с фиксированными идентификаторами и датой, по ней сверяется JSON из файла
    static let fixedEntry = Fixtures.entry(
        level: .warning,
        category: "payments",
        message: "Payment failed",
        date: Date(timeIntervalSince1970: Constants.fixedEntryTimestamp),
        id: Constants.entryID,
        launchID: Constants.launchID
    )

    /// Ответ сервера со статусом 200 для базового адреса
    static let okResponse = HTTPURLResponse(
        url: Constants.baseURL,
        statusCode: 200,
        httpVersion: nil,
        headerFields: nil
    )

    /// Нагрузка с телефоном под ключом phone
    static func phonePayload(_ phone: String) -> LogValue {
        return LogValue.object(["phone": LogValue.string(phone)])
    }

    /// Создаёт запись лога, неуказанные поля берутся по умолчанию
    static func entry(
        level: LogLevel = .info,
        category: LogCategory = .general,
        message: String = "Message",
        date: Date = Constants.baseDate,
        id: UUID = UUID(),
        launchID: UUID = Constants.launchID,
        payload: AnyLogPayload? = nil,
        network: NetworkRecord? = nil
    ) -> LogEntry {
        return LogEntry(
            id: id,
            date: date,
            launchID: launchID,
            level: level,
            category: category,
            message: message,
            source: LogSource(file: "App/Pay.swift", function: "pay()", line: 42),
            payload: payload ?? network.map { network in return AnyLogPayload(network) }
        )
    }

    /// Создаёт сетевую запись, nil в коде ответа значит обмен без ответа
    static func network(
        statusCode: Int? = 200,
        decodingError: String? = nil,
        method: String = "GET",
        url: String = Constants.baseURLString,
        headers: [String: String] = [:],
        body: String? = nil,
        responseHeaders: [String: String] = [:],
        responseBody: String? = nil,
        failure: NetworkRecord.Failure? = nil,
        duration: TimeInterval? = nil
    ) -> NetworkRecord {
        let response = statusCode.map { statusCode in
            return NetworkRecord.Response(
                statusCode: statusCode,
                headers: responseHeaders,
                body: responseBody,
                decodingError: decodingError
            )
        }

        return NetworkRecord(
            request: NetworkRecord.Request(url: url, method: method, headers: headers, body: body),
            response: response,
            failure: failure,
            duration: duration,
            serializationDuration: nil
        )
    }

    /// Создаёт сетевую запись из объектов Foundation
    static func networkFromFoundation(
        body: Data? = nil,
        response: HTTPURLResponse? = Fixtures.okResponse,
        error: (any Error)? = nil
    ) -> NetworkRecord {
        return NetworkRecord(
            request: URLRequest(url: Constants.baseURL),
            response: response,
            body: body,
            failure: error.map(NetworkRecord.Failure.init),
            decodingError: nil,
            duration: nil,
            serializationDuration: nil
        )
    }

    /// Читает файл из каталога Fixtures
    static func data(_ name: String) throws -> Data {
        guard
            let url = Bundle.module.url(
                forResource: name,
                withExtension: nil,
                subdirectory: Constants.directory
            )
        else {
            throw CocoaError(.fileNoSuchFile)
        }

        return try Data(contentsOf: url)
    }

    /// Читает текстовый файл из каталога Fixtures
    static func text(_ name: String) throws -> String {
        return String(decoding: try Fixtures.data(name), as: UTF8.self)
    }

    /// Ключ кодирования с произвольным именем для ошибок декодирования в тестах
    struct Key: CodingKey {
        /// Имя ключа
        var stringValue: String

        /// Числового значения у ключа нет
        var intValue: Int? {
            return nil
        }

        /// Создаёт ключ по имени
        init(stringValue: String) {
            self.stringValue = stringValue
        }

        /// Ключ по числу не поддерживается
        init?(intValue: Int) {
            return nil
        }
    }
}

// MARK: - Константы

extension Fixtures {
    enum Constants {
        /// Каталог с файлами фикстур в ресурсах тестов
        static let directory = "Fixtures"

        /// Базовый адрес тестового API
        static let baseURLString = "https://api.test/"

        /// Базовый адрес тестового API как URL
        static let baseURL = URL(string: Constants.baseURLString)!

        /// Адрес оплаты без query
        static let payURLString = "https://api.test/v1/pay"

        /// Адрес оплаты как URL
        static let payURL = URL(string: Constants.payURLString)!

        /// Телефон, который тесты маскируют
        static let phone = "79991234567"

        /// Телефон после маскирования
        static let maskedPhone = "***67"

        /// Момент времени, от которого считаются даты записей
        static let baseTimestamp: TimeInterval = 1_700_000_000

        /// Дата записей по умолчанию
        static let baseDate = Date(timeIntervalSince1970: Constants.baseTimestamp)

        /// Момент времени фиксированной записи с долями секунды
        static let fixedEntryTimestamp: TimeInterval = 1_700_000_000.123

        /// Идентификатор фиксированной записи
        static let entryID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

        /// Идентификатор запуска по умолчанию
        static let launchID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    }
}
