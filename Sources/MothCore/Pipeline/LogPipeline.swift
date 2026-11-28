import Foundation

/// Очередь записи с одним потребителем: собирает, маскирует, обрезает и раздаёт записи пачками
final class LogPipeline: Sendable {
    /// Наибольшее число ожидающих записей, сверх него выбрасываются самые старые
    static let backlogLimit = 10_000

    /// Хранилище записей
    private let storage: any LogStorage

    /// Получатели записей
    private let sinks: [any LogSink]

    /// Правила маскирования, nil – без маскирования
    private let masking: Moth.Masking?

    /// Обрезка больших полей
    private let truncator: LogTruncator

    /// Настройки вывода по категориям
    private let settings: CategorySettings

    /// Лимиты хранения, меняются на ходу из настроек
    private let retention: Locked<Moth.Retention>

    /// Текущее время для лимитов хранения и даты отчёта о потерях
    private let now: @Sendable () -> Date

    /// Идентификатор запуска для отчёта о потерях
    private let launchID: UUID

    /// Заготовки записей и команды, их забирает единственный потребитель
    private let queue = Locked(Queue())

    /// Сигналы потребителю, что в очереди появилась работа
    private let wakeups: AsyncStream<Void>.Continuation

    /// Сколько записей сохранено с запуска, по нему повторяется чистка по лимитам
    private let storedCount = Locked(0)

    /// Подписчики `changes` по идентификатору
    private let subscribers = Locked<[UUID: AsyncStream<LogChange>.Continuation]>([:])

    /// Запускает потребителя очереди, первой командой идёт чистка по лимитам хранения
    init(
        storage: any LogStorage,
        sinks: [any LogSink],
        masking: Moth.Masking?,
        truncator: LogTruncator,
        settings: CategorySettings,
        retention: Moth.Retention,
        now: @escaping @Sendable () -> Date,
        launchID: UUID
    ) {
        // Сигналы сливаются в один, потребитель за раз забирает всё, что накопилось
        let (stream, wakeups) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))

        self.storage = storage
        self.sinks = sinks
        self.masking = masking
        self.truncator = truncator
        self.settings = settings
        self.retention = Locked(retention)
        self.now = now
        self.launchID = launchID
        self.wakeups = wakeups

        self.startConsumer(of: stream)
        self.enqueueCommand(Command.applyRetention)
    }

    deinit {
        self.wakeups.finish()
        self.queue.withLock { queue in return queue.removeAllCommands() }
            .forEach(LogPipeline.resumeUnhandled)
        self.currentSubscribers().forEach { subscriber in subscriber.finish() }
    }

    /// Ставит заготовку записи в очередь и сразу возвращается
    func enqueue(_ draft: @escaping Draft) {
        self.queue.withLock { queue in
            queue.append(draft, limit: LogPipeline.backlogLimit)
        }

        self.wakeups.yield()
    }

    /// Ждёт, пока потребитель обработает записи и команды, поставленные до вызова
    func waitForQueue() async {
        await withCheckedContinuation { continuation in
            self.enqueueCommand(Command.barrier(continuation))
        }
    }

    /// Действующие лимиты хранения
    var currentRetention: Moth.Retention {
        return self.retention.withLock { retention in return retention }
    }

    /// Меняет лимиты хранения и ждёт чистки по ним после команд, поставленных до вызова
    func setRetention(_ retention: Moth.Retention) async {
        self.retention.withLock { current in
            current = retention
        }

        self.enqueueCommand(Command.applyRetention)
        await self.waitForQueue()
    }

    /// Удаляет записи под фильтры после команд, поставленных до вызова, и сообщает подписчикам
    func clear(matching query: LogQuery) async throws {
        try await withCheckedThrowingContinuation { continuation in
            self.enqueueCommand(Command.clear(query, continuation))
        }
    }

    /// Новый поток изменений журнала, у каждого обращения свой подписчик
    var changes: AsyncStream<LogChange> {
        let (stream, continuation) = AsyncStream<LogChange>.makeStream(
            bufferingPolicy: .bufferingNewest(Constants.changesBufferLimit)
        )
        let id = UUID()

        self.subscribers.withLock { subscribers in
            subscribers[id] = continuation
        }

        continuation.onTermination = { [weak self] _ in
            self?.subscribers.withLock { subscribers in
                subscribers[id] = nil
            }
        }

        return stream
    }

    /// Отдаёт изменение всем подписчикам
    func notify(_ change: LogChange) {
        self.currentSubscribers().forEach { subscriber in subscriber.yield(change) }
    }
}

// MARK: - Очередь

private extension LogPipeline {
    /// Запускает единственного потребителя очереди, после освобождения конвейера он завершается
    func startConsumer(of wakeups: AsyncStream<Void>) {
        Task { [weak self] in
            for await _ in wakeups {
                guard let pipeline = self else {
                    return
                }

                await pipeline.drainQueue()
            }
        }
    }

    /// Ставит команду в очередь после уже поставленных записей
    func enqueueCommand(_ command: Command) {
        self.queue.withLock { queue in
            queue.append(command)
        }

        self.wakeups.yield()
    }

    /// Выполняет работу из очереди, пока она не опустеет
    func drainQueue() async {
        while let work = self.nextWork() {
            switch work {
            case let .entries(drafts):
                await self.process(drafts.map { draft in return draft() })

            case let .dropped(count):
                await self.process([self.droppedEntry(count: count)])

            case let .command(command):
                await self.handle(command)
            }
        }
    }

    /// Следующая работа из очереди, без работы nil
    func nextWork() -> Work? {
        return self.queue.withLock { queue in
            return queue.next(batchLimit: Constants.batchLimit)
        }
    }

    /// Выполняет одну команду очереди
    func handle(_ command: Command) async {
        switch command {
        case .applyRetention:
            await self.applyRetention()

        case let .barrier(continuation):
            continuation.resume()

        case let .clear(query, continuation):
            await self.removeEntries(matching: query, resuming: continuation)
        }
    }

    /// Возобновляет ожидание команды, которую уже некому выполнить
    static func resumeUnhandled(_ command: Command) {
        switch command {
        case .applyRetention:
            return

        case let .barrier(continuation):
            continuation.resume()

        case let .clear(_, continuation):
            continuation.resume(throwing: CancellationError())
        }
    }

    /// Удаляет записи под фильтры, сообщает подписчикам и возобновляет вызов
    func removeEntries(
        matching query: LogQuery,
        resuming continuation: CheckedContinuation<Void, any Error>
    ) async {
        do {
            try await self.storage.remove(matching: query)
        } catch {
            continuation.resume(throwing: error)

            return
        }

        self.notify(.cleared(query))
        continuation.resume()
    }

    /// Снимок подписчиков, чтобы не держать замок во время отправки
    func currentSubscribers() -> [AsyncStream<LogChange>.Continuation] {
        return self.subscribers.withLock { subscribers in
            return Array(subscribers.values)
        }
    }
}

// MARK: - Обработка записи

private extension LogPipeline {
    /// Маскирует и обрезает записи, отдаёт получателям и сохраняет одной пачкой
    func process(_ entries: [LogEntry]) async {
        let stored = entries.compactMap { entry -> LogEntry? in
            let outgoing = self.truncatedIfNeeded(self.masked(entry))

            // Получатели идут первыми, чтобы сохранение и чистка по лимитам не задерживали консоль
            self.send(outgoing)

            guard self.settings.isEnabled(.storage, for: entry.category) else {
                return nil
            }

            return self.storedVersion(of: entry, outgoing: outgoing)
        }

        await self.store(stored)
    }

    /// Запись о том, сколько записей выброшено из переполненной очереди
    func droppedEntry(count: Int) -> LogEntry {
        return LogEntry(
            date: self.now(),
            launchID: self.launchID,
            level: .warning,
            category: .general,
            message: Constants.droppedPrefix + String(count) + Constants.droppedSuffix,
            source: LogSource(file: #fileID, function: #function, line: #line)
        )
    }

    /// Отдаёт запись получателям, у которых включено их назначение для категории
    func send(_ entry: LogEntry) {
        for sink in self.sinks where self.settings.isEnabled(sink.output, for: entry.category) {
            sink.receive(entry)
        }
    }

    /// Копия записи по правилам маскирования, без правил запись не меняется
    func masked(_ entry: LogEntry) -> LogEntry {
        guard let masking = self.masking else {
            return entry
        }

        return LogMasker(masking: masking).mask(entry)
    }

    /// Обрезает запись, только если в ней есть текст больше лимита
    func truncatedIfNeeded(_ entry: LogEntry) -> LogEntry {
        guard self.truncator.isOversized(entry) else {
            return entry
        }

        return self.truncator.truncated(entry)
    }

    /// Версия записи для хранилища, исходная только при storesUnmasked и без обрезки
    func storedVersion(of entry: LogEntry, outgoing: LogEntry) -> LogEntry {
        let keepsOriginal =
            self.masking?.storesUnmasked == true &&
            self.truncator.isOversized(entry) == false

        return keepsOriginal ? entry : outgoing
    }

    /// Сохраняет записи одной транзакцией, сообщает подписчикам и считает их для чистки
    func store(_ entries: [LogEntry]) async {
        guard entries.isEmpty == false else {
            return
        }

        let stored: [LogEntry]

        do {
            try await self.storage.append(entries)
            stored = entries
        } catch {
            // Одна запись, которая не сохраняется, не должна потерять всю пачку
            stored = await self.storeOneByOne(entries)
        }

        stored.forEach { entry in self.notify(.appended(entry)) }
        await self.countStoredEntries(stored.count)
    }

    /// Сохраняет записи по одной и возвращает сохранённые
    func storeOneByOne(_ entries: [LogEntry]) async -> [LogEntry] {
        var stored: [LogEntry] = []

        for entry in entries {
            do {
                try await self.storage.append([entry])
                stored.append(entry)
            } catch {
                // Логгеру некуда сообщить об ошибке хранилища, поэтому запись теряется
                continue
            }
        }

        return stored
    }

    /// Считает сохранённые записи и раз в интервал запускает чистку по лимитам
    func countStoredEntries(_ count: Int) async {
        let (before, after) = self.storedCount.withLock { stored in
            let before = stored
            stored += count

            return (before, stored)
        }

        let interval = Constants.retentionInterval

        guard after / interval > before / interval else {
            return
        }

        await self.applyRetention()
    }

    /// Удаляет записи сверх лимитов хранения, ошибка проглатывается
    func applyRetention() async {
        try? await self.storage.applyRetention(self.currentRetention, now: self.now())
    }
}

// MARK: - Команды

extension LogPipeline {
    /// Команда очереди записи
    enum Command: Sendable {
        /// Чистка по лимитам хранения
        case applyRetention

        /// Барьер, продолжение возобновляется после всех команд перед ним
        case barrier(CheckedContinuation<Void, Never>)

        /// Очистка записей под фильтры, продолжение возобновляется после удаления
        case clear(LogQuery, CheckedContinuation<Void, any Error>)
    }
}

// MARK: - Константы

private extension LogPipeline {
    enum Constants {
        /// Сколько последних изменений хранится для медленного подписчика
        static let changesBufferLimit = 100

        /// Через сколько сохранённых записей повторяется чистка по лимитам хранения
        static let retentionInterval = 500

        /// Наибольшее число записей в одной пачке сохранения
        static let batchLimit = 200

        /// Начало сообщения о выброшенных записях
        static let droppedPrefix = "Dropped "

        /// Конец сообщения о выброшенных записях
        static let droppedSuffix = " log entries"
    }
}
