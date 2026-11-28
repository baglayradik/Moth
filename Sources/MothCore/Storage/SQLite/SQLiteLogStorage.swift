import Foundation

/// Постоянное хранилище записей лога в базе SQLite с поиском по тексту
actor SQLiteLogStorage {
    /// Имя файла базы в каталоге хранилища
    static let fileName = "moth.sqlite"

    /// Имя, под которым откладывается повреждённый файл базы
    static let corruptedFileName = "moth.corrupted.sqlite"

    /// Наибольшее число записей в буфере, пока база недоступна
    static let pendingLimit = 1000

    /// Пауза между попытками открыть недоступную базу при записи
    static let retryInterval: TimeInterval = 5

    /// Каталог по умолчанию – Moth в каталоге приложения внутри Application Support
    static var defaultDirectory: URL {
        // Без идентификатора бандла несколько приложений вне песочницы делили бы одну базу
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let base = Bundle.main.bundleIdentifier.map { bundleID in
            return support.appendingPathComponent(bundleID, isDirectory: true)
        } ?? support

        return base.appendingPathComponent(Constants.defaultDirectoryName, isDirectory: true)
    }

    /// Каталог базы
    let directory: URL

    /// Источник текущего времени
    let now: @Sendable () -> Date

    /// Открытое соединение, nil – база ещё не открыта или недоступна
    var connection: SQLiteConnection?

    /// Записи, которые ждут записи в базу, пока она недоступна, в порядке добавления
    var pending: [LogEntry] = []

    /// Время последней попытки открыть базу
    var lastOpenAttempt: Date?

    /// Время последней неудачной записи в открытую базу, например при нехватке места
    var lastWriteFailure: Date?

    /// Создаёт хранилище, база открывается при первом обращении
    init(directory: URL, now: @escaping @Sendable () -> Date = Date.init) {
        self.directory = directory
        self.now = now
    }
}

// MARK: - LogStorage

extension SQLiteLogStorage: LogStorage {
    /// Добавляет записи одной транзакцией, запись с уже сохранённым идентификатором пропускается
    func append(_ entries: [LogEntry]) throws {
        try self.store(entries, retryingOpenAfter: SQLiteLogStorage.retryInterval)
    }

    /// Возвращает записи под запрос, JSON разбирается вне актора, чтобы чтение не держало запись
    nonisolated func entries(matching query: LogQuery) async throws -> [LogEntry] {
        switch try await self.rows(matching: query) {
        case let .stored(payloads):
            let decoder = JSONDecoder.moth()

            // Одна испорченная запись не должна ломать просмотр всего лога
            return payloads.compactMap { payload in
                return try? decoder.decode(LogEntry.self, from: payload)
            }

        case let .buffered(entries):
            return entries
        }
    }

    /// Считает записи, подходящие под фильтры запроса
    func count(matching query: LogQuery) throws -> Int {
        let statement = SQLiteLogStorage.countCommand(for: query)
        let counts: [Int64]

        do {
            counts = try self.withDatabase(retryingOpenAfter: nil) { connection in
                return try connection.query(statement.sql, statement.values) { row in
                    return row.integer(.zero)
                }
            }
        } catch is SQLiteLogStorage.UnavailableError {
            return self.pending.count { entry in return query.matches(entry) }
        }

        return Int(counts.first ?? .zero)
    }

    /// Удаляет записи, подходящие под фильтры запроса, из базы и из буфера
    func remove(matching query: LogQuery) throws {
        let statement = SQLiteLogStorage.removeCommand(for: query)

        self.pending.removeAll { entry in return query.matches(entry) }

        if SQLiteLogStorage.filter(for: query).sql.isEmpty {
            // В отложенной повреждённой базе есть записи, полная очистка не должна их оставить
            let corruptedURL = self.directory.appendingPathComponent(
                SQLiteLogStorage.corruptedFileName
            )
            try? FileManager.default.removeItem(at: corruptedURL)
        }

        do {
            try self.withDatabase(retryingOpenAfter: nil) { connection in
                try connection.run(statement.sql, statement.values)
            }
        } catch is SQLiteLogStorage.UnavailableError {
            // shortcut: при закрытой базе файл не чистится, запоминать очистку, если станет важно
            return
        }
    }

    /// Удаляет записи старше maxAge, затем самые старые, пока база больше maxSize
    func applyRetention(_ retention: Moth.Retention, now: Date) throws {
        do {
            try self.withDatabase(retryingOpenAfter: nil) { connection in
                try self.enforceRetention(retention, now: now, in: connection)
            }
        } catch is SQLiteLogStorage.UnavailableError {
            // Буфер недоступной базы ограничен pendingLimit, поэтому лимиты к нему не применяются
            return
        }
    }

    /// Сразу пробует открыть недоступную базу и дописать в неё буфер
    func reopenIfNeeded() async {
        guard self.connection == nil else {
            return
        }

        // store бросает только ошибку кодирования новых записей, а их здесь нет
        try? self.store([], retryingOpenAfter: .zero)
    }
}

// MARK: - Строки выборки

extension SQLiteLogStorage {
    /// Строки выборки: JSON записей из базы или записи буфера, пока база недоступна
    enum Rows: Sendable {
        /// JSON записей из базы
        case stored([Data])

        /// Записи буфера
        case buffered([LogEntry])
    }

    /// Строки под запрос без разбора JSON, при недоступной базе – записи буфера
    func rows(matching query: LogQuery) throws -> Rows {
        let statement = SQLiteLogStorage.entriesCommand(for: query)

        do {
            let payloads = try self.withDatabase(retryingOpenAfter: nil) { connection in
                return try connection.query(statement.sql, statement.values) { row in
                    return row.blob(.zero)
                }
            }

            return Rows.stored(payloads)
        } catch is SQLiteLogStorage.UnavailableError {
            return Rows.buffered(self.pending.applying(query))
        }
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Имя каталога хранилища по умолчанию
        static let defaultDirectoryName = "Moth"
    }
}
