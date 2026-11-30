import Foundation

// MARK: - Запись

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

    /// Ставит в очередь заготовку записи, сообщение и нагрузку собирает потребитель очереди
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
    /// Ставит в очередь запись о запуске, сведения приложения важнее собранных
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
