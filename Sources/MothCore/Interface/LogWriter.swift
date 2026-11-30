import Foundation

/// Writes entries and network exchanges to the log
public protocol LogWriter: Sendable {
    /// Writes an entry if its level and category settings let it through
    func log(
        level: LogLevel,
        message: String,
        category: LogCategory,
        metadata: [String: String],
        payload: (any LogPayload)?,
        source: LogSource
    )

    /// Writes a network exchange with the level derived from its status
    func network(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: (any Error)?,
        duration: TimeInterval?,
        serializationDuration: TimeInterval?,
        source: LogSource
    )

    /// Writes a response that failed to decode into a model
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
    /// Writes an entry from the call site if its level and category settings let it through
    public func log(
        level: LogLevel,
        message: String,
        category: LogCategory = .general,
        metadata: [String: String] = [:],
        payload: (any LogPayload)? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        self.log(
            level: level,
            message: message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }

    /// Writes a debug entry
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
            level: .debug,
            message: message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }

    /// Writes an info entry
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
            level: .info,
            message: message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }

    /// Writes a warning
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
            level: .warning,
            message: message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }

    /// Writes an error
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
            level: .error,
            message: message,
            category: category,
            metadata: metadata,
            payload: payload,
            source: LogSource(file: file, function: function, line: line)
        )
    }
}

// MARK: - Сетевые записи

extension LogWriter {
    /// Writes a network exchange from the call site with the level derived from its status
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

    /// Writes a response from the call site that failed to decode into a model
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
