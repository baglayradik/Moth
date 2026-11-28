import Foundation

extension Moth {
    /// Ставит в очередь сетевой обмен, уровень записи выводится из статуса
    public func network(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: (any Error)? = nil,
        duration: TimeInterval? = nil,
        serializationDuration: TimeInterval? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        let status = NetworkRecord.status(
            statusCode: response?.statusCode,
            hasDecodingError: false
        )

        guard self.accepts(status.level, category: .network) else {
            return
        }

        // Error не Sendable, поэтому ошибка описывается сразу, а тела переводятся в текст позже
        let failure = error.map(NetworkRecord.Failure.init)
        let source = LogSource(file: file, function: function, line: line)

        self.enqueueNetwork(level: status.level, source: source) {
            return NetworkRecord(
                request: request,
                response: response,
                body: body,
                failure: failure,
                decodingError: nil,
                duration: duration,
                serializationDuration: serializationDuration
            )
        }
    }

    /// Ставит в очередь ответ, который не разобрался в модель, без ответа – обмен без ответа
    public func networkDecodingFailed(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: any Error,
        duration: TimeInterval? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        let status = NetworkRecord.status(
            statusCode: response?.statusCode,
            hasDecodingError: response != nil
        )

        guard self.accepts(status.level, category: .network) else {
            return
        }

        // Без ответа ошибку разбора некуда положить, поэтому она становится ошибкой обмена
        let failure = response == nil ? NetworkRecord.Failure(error) : nil
        let decodingError = response.map { _ in
            return NetworkRecord.Response.decodingErrorText(error)
        }
        let source = LogSource(file: file, function: function, line: line)

        self.enqueueNetwork(level: status.level, source: source) {
            return NetworkRecord(
                request: request,
                response: response,
                body: body,
                failure: failure,
                decodingError: decodingError,
                duration: duration,
                serializationDuration: nil
            )
        }
    }
}

// MARK: - Сетевая запись

private extension Moth {
    /// Ставит в очередь запись категории network, саму сетевую запись собирает потребитель
    func enqueueNetwork(
        level: LogLevel,
        source: LogSource,
        record: @escaping @Sendable () -> NetworkRecord
    ) {
        self.enqueue(level: level, category: .network, metadata: [:], source: source) {
            let record = record()

            return (message: Moth.networkMessage(record.request), payload: AnyLogPayload(record))
        }
    }

    /// Метод и адрес без query, фрагмента и учётных данных
    static func networkMessage(_ request: NetworkRecord.Request) -> String {
        guard var components = URLComponents(string: request.url) else {
            return request.method
        }

        // Query и учётные данные могут содержать персональные данные, а сообщение не маскируется
        components.query = nil
        components.fragment = nil
        components.user = nil
        components.password = nil

        guard let url = components.string, url.isEmpty == false else {
            return request.method
        }

        return request.method + Constants.messageSeparator + url
    }
}

// MARK: - Константы

private extension Moth {
    enum Constants {
        /// Разделитель метода и адреса в сообщении сетевой записи
        static let messageSeparator = " "
    }
}
