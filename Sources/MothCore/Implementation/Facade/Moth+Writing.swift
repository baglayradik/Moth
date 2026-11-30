import Foundation

// MARK: - Writing

extension Moth: LogWriter {
    /// Queues an entry if its level and category settings let it through
    public func log(
        level: LogLevel,
        message: String,
        category: LogCategory,
        payload: (any LogPayload)?,
        source: LogSource
    ) {
        guard self.accepts(level, category: category) else {
            return
        }

        self.enqueue(level: level, category: category, source: source) {
            let wrappedPayload = payload.map { payload in return AnyLogPayload(payload) }

            return (message: message, payload: wrappedPayload)
        }
    }

    /// Queues an entry draft, the queue consumer builds its message and payload
    func enqueue(
        level: LogLevel,
        category: LogCategory,
        source: LogSource,
        content: @escaping @Sendable () -> (message: String, payload: AnyLogPayload?)
    ) {
        let date = self.now()
        let launchID = self.launchID

        self.pipeline.enqueue {
            let content = content()

            return LogEntry(
                date: date,
                launchID: launchID,
                level: level,
                category: category,
                message: content.message,
                source: source,
                payload: content.payload
            )
        }
    }
}

// MARK: - Filter

extension Moth {
    /// Checks the level and that the category has an enabled output, a sink output counts too
    func accepts(_ level: LogLevel, category: LogCategory) -> Bool {
        guard level >= self.minimumLevel else {
            return false
        }

        return self.outputs.contains { output in
            return self.settings.isEnabled(output, for: category)
        }
    }
}

// MARK: - Launch entry

extension Moth {
    /// Queues the launch entry, app-provided info overrides collected values
    func enqueueLaunchEntry(launchInfo: [String: String]) {
        let info = LaunchInfo.values().merging(launchInfo) { _, appValue in
            return appValue
        }

        let entry = LogEntry(
            date: self.now(),
            launchID: self.launchID,
            level: .info,
            category: .lifecycle,
            message: LaunchInfo.message,
            source: LogSource(file: #fileID, function: #function, line: #line),
            payload: AnyLogPayload(LogValue.object(info.mapValues(LogValue.string)))
        )

        self.pipeline.enqueue { return entry }
    }
}

// MARK: - Network

extension Moth {
    /// Queues a network exchange, the entry level comes from the response status
    public func network(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: (any Error)?,
        duration: TimeInterval?,
        serializationDuration: TimeInterval?,
        source: LogSource
    ) {
        let status = NetworkRecord.status(
            statusCode: response?.statusCode,
            hasDecodingError: false
        )

        guard self.accepts(status.level, category: .network) else {
            return
        }

        // Error is not Sendable, so it is described now and bodies become text later
        let failure = error.map(NetworkRecord.Failure.init)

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

    /// Queues a response that failed to decode into a model
    public func networkDecodingFailed(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: any Error,
        duration: TimeInterval?,
        source: LogSource
    ) {
        let status = NetworkRecord.status(
            statusCode: response?.statusCode,
            hasDecodingError: response != nil
        )

        guard self.accepts(status.level, category: .network) else {
            return
        }

        // Without a response the decoding error has nowhere to go, so it becomes the failure
        let failure = response == nil ? NetworkRecord.Failure(error) : nil
        // String(describing:) keeps the field path of a decoding error, unlike localizedDescription
        let decodingError = response.map { _ in
            return String(describing: error)
        }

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

// MARK: - Network entry

private extension Moth {
    /// Queues a network category entry, the queue consumer builds the network record
    func enqueueNetwork(
        level: LogLevel,
        source: LogSource,
        record: @escaping @Sendable () -> NetworkRecord
    ) {
        self.enqueue(level: level, category: .network, source: source) {
            let record = record()

            return (message: Moth.networkMessage(record.request), payload: AnyLogPayload(record))
        }
    }

    /// Method and URL without query, fragment and credentials
    static func networkMessage(_ request: NetworkRecord.Request) -> String {
        guard var components = URLComponents(string: request.url) else {
            return request.method
        }

        // Query and credentials may hold personal data, and the message is not masked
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

// MARK: - Constants

private extension Moth {
    enum Constants {
        /// Separator between the method and URL in a network entry message
        static let messageSeparator = " "
    }
}
