import Foundation

extension LogEntry {
    /// One-line summary of the entry, for a network exchange its method, path, status and duration
    public var summary: String {
        return self.summary(network: self.network)
    }

    /// Длительность в целых миллисекундах
    static func durationText(_ duration: TimeInterval) -> String {
        let milliseconds = Int((duration * Constants.millisecondsInSecond).rounded())

        return String(milliseconds) + Constants.millisecondsSuffix
    }

    /// Console text: category and summary, then the payload or network details line by line
    public var consoleText: String {
        return self.consoleText(network: self.network)
    }

    /// Текст для консоли по уже разобранной сетевой записи
    func consoleText(network: NetworkRecord?) -> String {
        let header = Constants.categoryOpening + self.category.rawValue
            + Constants.categoryClosing + self.summary(network: network)

        guard let network else {
            let payloadLines = self.payloadText.map { text in return [text] } ?? []

            return ([header] + payloadLines).joined(separator: Constants.lineBreak)
        }

        return ([header] + LogEntry.networkLines(network)).joined(separator: Constants.lineBreak)
    }

    /// Нагрузка для консоли: текст как есть, остальное – компактным JSON
    var payloadText: String? {
        guard let value = self.payload?.value else {
            return nil
        }

        if case let LogValue.string(text) = value {
            return text
        }

        guard let data = try? JSONEncoder.moth().encode(value) else {
            return nil
        }

        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: - Описание

private extension LogEntry {
    /// Описание записи по уже разобранной сетевой записи
    func summary(network: NetworkRecord?) -> String {
        guard let network else {
            return self.message
        }

        return LogEntry.networkSummary(network)
    }

    /// Описание сетевой записи: метод, путь, статус и длительность
    static func networkSummary(_ network: NetworkRecord) -> String {
        let base = LogEntry.networkSummaryWithoutDuration(network)

        switch network.status {
        case .success, .warning, .serverError:
            let duration = network.duration.map { duration in
                return Constants.durationSeparator + LogEntry.durationText(duration)
            }

            return base + (duration ?? String())

        case .noResponse, .decodingFailure:
            return base
        }
    }

    /// Описание сетевой записи без длительности: метод, путь и статус
    static func networkSummaryWithoutDuration(_ network: NetworkRecord) -> String {
        let request = network.request
        let path = LogEntry.path(of: request.url)
        let prefix = request.method + Constants.messageSeparator + path + Constants.arrow

        switch network.status {
        case let .success(code), let .warning(code), let .serverError(code):
            return prefix + String(code)

        case .noResponse:
            return prefix + Constants.noResponse

        case .decodingFailure:
            return prefix + Constants.decodingFailed
        }
    }

    /// Путь адреса для описания, у адреса без пути – корень
    static func path(of url: String) -> String {
        guard let path = URLComponents(string: url)?.path else {
            return url
        }

        return path.isEmpty ? Constants.rootPath : path
    }
}

// MARK: - Сетевые детали

private extension LogEntry {
    /// Строки сетевой записи: запрос, ответ, ошибки и длительности
    static func networkLines(_ network: NetworkRecord) -> [String] {
        return
            LogEntry.requestLines(network.request) +
            (network.response.map(LogEntry.responseLines) ?? []) +
            LogEntry.problemLines(network) +
            LogEntry.durationLines(network)
    }

    /// Строки запроса: метод с адресом, заголовки и тело
    static func requestLines(_ request: NetworkRecord.Request) -> [String] {
        let headers = LogEntry.headerLines(request.headers)

        return
            [request.method + Constants.messageSeparator + request.url] +
            LogEntry.sectionLines(Constants.requestHeaders, headers) +
            LogEntry.sectionLines(Constants.requestBody, LogEntry.bodyLines(request.body))
    }

    /// Строки ответа: код, заголовки и тело
    static func responseLines(_ response: NetworkRecord.Response) -> [String] {
        let headers = LogEntry.headerLines(response.headers)

        return
            [Constants.statusLabel + String(response.statusCode)] +
            LogEntry.sectionLines(Constants.responseHeaders, headers) +
            LogEntry.sectionLines(Constants.responseBody, LogEntry.bodyLines(response.body))
    }

    /// Строки ошибки разбора и транспортной ошибки, если они есть
    static func problemLines(_ network: NetworkRecord) -> [String] {
        let decodingError = network.response?.decodingError.map { error in
            return Constants.decodingErrorLabel + error
        }

        let failure = network.failure.map { failure in
            let parts = [failure.domain, String(failure.code), failure.message]

            return Constants.failureLabel + parts.joined(separator: Constants.messageSeparator)
        }

        return [decodingError, failure].compactMap { line in return line }
    }

    /// Строки длительности обмена и разбора ответа, если они измерены
    static func durationLines(_ network: NetworkRecord) -> [String] {
        let duration = network.duration.map { duration in
            return Constants.durationLabel + LogEntry.durationText(duration)
        }

        let serialization = network.serializationDuration.map { duration in
            return Constants.serializationLabel + LogEntry.durationText(duration)
        }

        return [duration, serialization].compactMap { line in return line }
    }

    /// Метка части и её строки с отступом, пустая часть не выводится
    static func sectionLines(_ label: String, _ content: [String]) -> [String] {
        guard content.isEmpty == false else {
            return []
        }

        return [label] + content.map { line in return Constants.indent + line }
    }

    /// Заголовки строками «имя: значение» по алфавиту имён без учёта регистра
    static func headerLines(_ headers: [String: String]) -> [String] {
        return headers
            .sorted { lhs, rhs in return lhs.key.lowercased() < rhs.key.lowercased() }
            .map { pair in return pair.key + Constants.valueSeparator + pair.value }
    }

    /// Строки тела без пробелов по краям
    static func bodyLines(_ body: String?) -> [String] {
        let text = body?.trimmingCharacters(in: .whitespacesAndNewlines) ?? String()

        guard text.isEmpty == false else {
            return []
        }

        return text
            .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map(String.init)
    }
}

// MARK: - Константы

private extension LogEntry {
    enum Constants {
        /// Начало категории в строке консоли
        static let categoryOpening = "["

        /// Конец категории в строке консоли
        static let categoryClosing = "] "

        /// Путь адреса без пути
        static let rootPath = "/"

        /// Разделитель строк текста
        static let lineBreak = "\n"

        /// Разделитель ключа и значения
        static let valueSeparator = ": "

        /// Отступ строк внутри части
        static let indent = "    "

        /// Разделитель статуса и длительности в описании
        static let durationSeparator = " · "

        /// Число миллисекунд в секунде
        static let millisecondsInSecond: TimeInterval = 1000

        /// Подпись миллисекунд
        static let millisecondsSuffix = " ms"

        /// Стрелка между адресом и статусом в описании
        static let arrow = " → "

        /// Разделитель метода и адреса
        static let messageSeparator = " "

        /// Метка заголовков запроса
        static let requestHeaders = "Request headers:"

        /// Метка тела запроса
        static let requestBody = "Request body:"

        /// Метка заголовков ответа
        static let responseHeaders = "Response headers:"

        /// Метка тела ответа
        static let responseBody = "Response body:"

        /// Метка кода ответа
        static let statusLabel = "Status: "

        /// Метка ошибки разбора
        static let decodingErrorLabel = "Decoding error: "

        /// Метка ошибки обмена
        static let failureLabel = "Failure: "

        /// Метка длительности обмена
        static let durationLabel = "Duration: "

        /// Метка длительности сериализации
        static let serializationLabel = "Serialization: "

        /// Статус обмена без ответа
        static let noResponse = "no response"

        /// Статус обмена с ошибкой разбора
        static let decodingFailed = "decoding failed"
    }
}
