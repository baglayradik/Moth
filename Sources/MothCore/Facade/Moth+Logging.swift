import Foundation

// MARK: - Запись

extension Moth {
    /// Ставит запись в очередь, если уровень и настройки категории её пропускают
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
        guard self.accepts(level, category: category) else {
            return
        }

        let source = LogSource(file: file, function: function, line: line)

        self.enqueue(level: level, category: category, metadata: metadata, source: source) {
            let wrappedPayload = payload.map { payload in return AnyLogPayload(payload) }

            return (message: message, payload: wrappedPayload)
        }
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
            file: file,
            function: function,
            line: line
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
            file: file,
            function: function,
            line: line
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
            file: file,
            function: function,
            line: line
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
            file: file,
            function: function,
            line: line
        )
    }

    /// Ставит в очередь заготовку записи, сообщение и нагрузку собирает потребитель очереди
    func enqueue(
        level: LogLevel,
        category: LogCategory,
        metadata: [String: String],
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
                metadata: metadata,
                source: source,
                payload: content.payload
            )
        }
    }
}

// MARK: - Фильтр

extension Moth {
    /// Проверяет уровень и то, что у категории включён хотя бы один вывод, свой у получателя тоже
    func accepts(_ level: LogLevel, category: LogCategory) -> Bool {
        guard level >= self.minimumLevel else {
            return false
        }

        return self.outputs.contains { output in
            return self.settings.isEnabled(output, for: category)
        }
    }
}

// MARK: - Запись о запуске

extension Moth {
    /// Ставит в очередь запись о запуске, метаданные приложения важнее собранных
    func enqueueLaunchEntry(launchMetadata: [String: String]) {
        let metadata = LaunchInfo.metadata().merging(launchMetadata) { _, appValue in
            return appValue
        }

        let entry = LogEntry(
            date: self.now(),
            launchID: self.launchID,
            level: .info,
            category: .lifecycle,
            message: LaunchInfo.message,
            metadata: metadata,
            source: LogSource(file: #fileID, function: #function, line: #line)
        )

        self.pipeline.enqueue { return entry }
    }
}
