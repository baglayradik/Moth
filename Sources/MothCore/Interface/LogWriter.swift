import Foundation

/// Запись в журнал: обычные записи и сетевые обмены, его получают модули фич
public protocol LogWriter: Sendable {
    /// Ставит запись в очередь, если уровень и настройки категории её пропускают
    func log(
        _ level: LogLevel,
        _ message: String,
        category: LogCategory,
        metadata: [String: String],
        payload: (any LogPayload)?,
        source: LogSource
    )

    /// Ставит в очередь сетевой обмен, уровень записи выводится из статуса
    func network(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: (any Error)?,
        duration: TimeInterval?,
        serializationDuration: TimeInterval?,
        source: LogSource
    )

    /// Ставит в очередь ответ, который не разобрался в модель, без ответа – обмен без ответа
    func networkDecodingFailed(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: any Error,
        duration: TimeInterval?,
        source: LogSource
    )
}

// MARK: - Записи по уровням

extension LogWriter {
    /// Ставит запись в очередь с местом вызова, если уровень и настройки категории её пропускают
    public func log(
        _ level: LogLevel,
        _ message: String,
        category: LogCategory = .general,
        metadata: [String: String] = [:],
        payload: (any LogPayload)? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        self.log(
            level,
            message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }

    /// Ставит в очередь отладочную запись
    public func debug(
        _ message: String,
        category: LogCategory = .general,
        metadata: [String: String] = [:],
        payload: (any LogPayload)? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        self.log(
            .debug,
            message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }

    /// Ставит в очередь информационную запись
    public func info(
        _ message: String,
        category: LogCategory = .general,
        metadata: [String: String] = [:],
        payload: (any LogPayload)? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        self.log(
            .info,
            message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }

    /// Ставит в очередь предупреждение
    public func warning(
        _ message: String,
        category: LogCategory = .general,
        metadata: [String: String] = [:],
        payload: (any LogPayload)? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        self.log(
            .warning,
            message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }

    /// Ставит в очередь ошибку
    public func error(
        _ message: String,
        category: LogCategory = .general,
        metadata: [String: String] = [:],
        payload: (any LogPayload)? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        self.log(
            .error,
            message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }
}

// MARK: - Сетевые записи

extension LogWriter {
    /// Ставит в очередь сетевой обмен с местом вызова, уровень записи выводится из статуса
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
        self.network(
            request: request,
            response: response,
            body: body,
            error: error,
            duration: duration,
            serializationDuration: serializationDuration,
            source: LogSource(file: file, function: function, line: line)
        )
    }

    /// Ставит в очередь неразобранный ответ с местом вызова, без ответа – обмен без ответа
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
        self.networkDecodingFailed(
            request: request,
            response: response,
            body: body,
            error: error,
            duration: duration,
            source: LogSource(file: file, function: function, line: line)
        )
    }
}
