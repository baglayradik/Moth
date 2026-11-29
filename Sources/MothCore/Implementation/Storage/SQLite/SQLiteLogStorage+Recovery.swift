import Foundation

// MARK: - Буфер

extension SQLiteLogStorage {
    /// Ошибка недоступной базы, при которой хранилище работает с буфером
    struct UnavailableError: Error {}

    /// Дописывает буфер и записи одной транзакцией, при недоступной базе оставляет их в буфере
    func store(_ entries: [LogEntry], retryingOpenAfter interval: TimeInterval) throws {
        let encoder = JSONEncoder.moth()
        // Новые записи кодируются сразу, чтобы ошибка кодирования дошла до вызывающего
        let newRows = try self.encodedRows(of: entries, with: encoder)

        guard self.isWriteDue(retryingAfter: interval) else {
            self.buffer(entries)

            return
        }

        do {
            try self.withDatabase(retryingOpenAfter: interval) { connection in
                // Буфер кодируется только при открытой базе и идёт первым, сохраняя порядок записей
                let rows = try self.encodedRows(of: self.pending, with: encoder) + newRows

                try connection.transaction { () throws(SQLiteError) in
                    for row in rows {
                        try self.insert(row.entry, payload: row.payload, into: connection)
                    }
                }
            }
        } catch {
            // Без паузы после ошибки диска каждая новая запись заново писала бы весь буфер
            if error is SQLiteLogStorage.UnavailableError == false {
                self.lastWriteFailure = self.now()
            }

            // Записи не теряются ни при недоступной базе, ни при ошибке диска
            self.buffer(entries)

            return
        }

        self.pending.removeAll()
        self.lastWriteFailure = nil
    }

    /// Выполняет действие с базой, при порче пересоздаёт базу и повторяет действие один раз
    func withDatabase<T>(
        retryingOpenAfter interval: TimeInterval?,
        _ body: (SQLiteConnection) throws -> T
    ) throws -> T {
        let connection = try self.availableConnection(retryingOpenAfter: interval)

        do {
            return try body(connection)
        } catch {
            guard (error as? SQLiteError)?.isCorruption == true else {
                throw error
            }

            return try self.retriedOnFreshDatabase(body)
        }
    }
}

// MARK: - Повторное открытие

private extension SQLiteLogStorage {
    /// Открытое соединение или новое, если с прошлой попытки открыть базу прошло interval
    func availableConnection(
        retryingOpenAfter interval: TimeInterval?
    ) throws(SQLiteLogStorage.UnavailableError) -> SQLiteConnection {
        if let connection = self.connection {
            return connection
        }

        if let lastOpenAttempt = self.lastOpenAttempt {
            guard
                let interval,
                self.isOpenAttemptDue(after: lastOpenAttempt, interval: interval)
            else {
                throw SQLiteLogStorage.UnavailableError()
            }
        }

        do throws(SQLiteError) {
            return try self.openDatabase()
        } catch {
            throw SQLiteLogStorage.UnavailableError()
        }
    }

    /// Проверяет, пора ли снова писать в базу после неудачной записи
    func isWriteDue(retryingAfter interval: TimeInterval) -> Bool {
        guard let lastWriteFailure = self.lastWriteFailure else {
            return true
        }

        return self.isOpenAttemptDue(after: lastWriteFailure, interval: interval)
    }

    /// Проверяет, пора ли снова пробовать открыть базу после попытки в lastOpenAttempt
    func isOpenAttemptDue(after lastOpenAttempt: Date, interval: TimeInterval) -> Bool {
        let elapsed = self.now().timeIntervalSince(lastOpenAttempt)

        // Часы, переведённые назад, не должны навсегда отключить повторные попытки
        return interval == .zero || elapsed < .zero || elapsed >= interval
    }

    /// Открывает базу и отмечает время попытки, повреждённую базу пересоздаёт
    func openDatabase() throws(SQLiteError) -> SQLiteConnection {
        self.lastOpenAttempt = self.now()

        do throws(SQLiteError) {
            return try self.openedConnection()
        } catch {
            guard error.isCorruption else {
                throw error
            }

            return try self.openFreshDatabase()
        }
    }

    /// Повторяет действие на новой базе, при второй ошибке закрывает базу до следующей попытки
    func retriedOnFreshDatabase<T>(
        _ body: (SQLiteConnection) throws -> T
    ) throws(SQLiteLogStorage.UnavailableError) -> T {
        do {
            return try body(try self.openFreshDatabase())
        } catch {
            // Вторая ошибка не ведёт к новому восстановлению, чтобы порча не зациклила запись
            self.closeConnection()

            throw SQLiteLogStorage.UnavailableError()
        }
    }

    /// Закрывает соединение и отмечает время, от которого считается пауза до следующей попытки
    func closeConnection() {
        self.connection?.close()
        self.connection = nil
        self.lastOpenAttempt = self.now()
    }

    /// Записи вместе с их JSON для вставки в базу
    func encodedRows(
        of entries: [LogEntry],
        with encoder: JSONEncoder
    ) throws -> [(entry: LogEntry, payload: Data)] {
        return try entries.map { entry in
            return (entry: entry, payload: try encoder.encode(entry))
        }
    }

    /// Добавляет записи в буфер и вытесняет самые старые сверх лимита
    func buffer(_ entries: [LogEntry]) {
        self.pending.append(contentsOf: entries)

        let overflow = self.pending.count - SQLiteLogStorage.pendingLimit

        guard overflow > .zero else {
            return
        }

        self.pending.removeFirst(overflow)
    }
}

// MARK: - Повреждённая база

private extension SQLiteLogStorage {
    /// Откладывает повреждённую базу и открывает вместо неё новую
    func openFreshDatabase() throws(SQLiteError) -> SQLiteConnection {
        self.setAsideCorruptedDatabase()
        self.lastOpenAttempt = self.now()

        return try self.openedConnection()
    }

    /// Закрывает базу, переименовывает её файл в corruptedFileName и удаляет файлы журнала
    func setAsideCorruptedDatabase() {
        // Соединение закрывается до переименования, иначе при закрытии оно тронет файлы новой базы
        self.connection?.close()
        self.connection = nil

        let fileManager = FileManager.default
        let databasePath = self.databaseURL.path
        let corruptedURL = self.directory.appendingPathComponent(
            SQLiteLogStorage.corruptedFileName
        )
        // Если файл не отложился, новая база снова окажется повреждённой и открытие бросит ошибку
        try? fileManager.removeItem(at: corruptedURL)
        try? fileManager.moveItem(at: self.databaseURL, to: corruptedURL)

        for suffix in Constants.journalSuffixes {
            try? fileManager.removeItem(atPath: databasePath + suffix)
        }
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Окончания имён файлов журнала WAL и общей памяти рядом с файлом базы
        static let journalSuffixes = ["-wal", "-shm"]
    }
}
