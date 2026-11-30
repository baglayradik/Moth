import Foundation

// MARK: - Хранение

extension SQLiteLogStorage {
    /// Размер файла базы в байтах
    func size() -> Int? {
        do {
            return try self.withDatabase(retryingOpenAfter: nil) { connection in
                return try self.databaseSize(connection)
            }
        } catch {
            return nil
        }
    }

    /// Удаляет записи старше maxAge, затем самые старые, пока база больше maxSize
    func enforceRetention(
        _ retention: LogRetention,
        now: Date,
        in connection: SQLiteConnection
    ) throws(SQLiteError) {
        if let maxAge = retention.maxAge?.seconds {
            try self.removeEntries(olderThan: now.addingTimeInterval(-maxAge), in: connection)
        }

        guard let maxSize = retention.maxSize?.bytes, maxSize > .zero else {
            return
        }

        try self.shrink(toMaxSize: maxSize, in: connection)
    }

    /// Удаляет записи старше даты
    func removeEntries(
        olderThan threshold: Date,
        in connection: SQLiteConnection
    ) throws(SQLiteError) {
        // Полный VACUUM переписал бы весь файл, место возвращает incremental_vacuum при сжатии
        try connection.run(
            Constants.deleteOlder,
            [.real(threshold.timeIntervalSince1970)]
        )
    }

    /// Удаляет самые старые записи, пока база не уложится в лимит размера
    func shrink(toMaxSize maxSize: Int, in connection: SQLiteConnection) throws(SQLiteError) {
        var hasDeleted = false

        for _ in .zero..<Constants.maxIterations {
            let size = try self.databaseSize(connection)

            guard size > maxSize else {
                break
            }

            let count = try self.entriesCount(connection)

            // Пустая таблица уменьшиться уже не может
            guard count > .zero else {
                break
            }

            try connection.run(
                Constants.deleteOldest,
                [.integer(Int64(self.rowsToDelete(size: size, count: count, maxSize: maxSize)))]
            )
            hasDeleted = true
            // Без слияния сегментов индекс FTS хранит удалённые данные и база не уменьшается
            try connection.execute(Constants.mergeSearchIndex)
            try connection.execute(Constants.incrementalVacuum)
        }

        guard hasDeleted else {
            return
        }

        // Полное слияние дорогое, поэтому оно одно на весь проход, а не на каждый шаг
        try connection.execute(Constants.optimizeSearchIndex)
        try connection.execute(Constants.incrementalVacuum)
        try connection.execute(Constants.checkpoint)
    }
}

// MARK: - Измерение

private extension SQLiteLogStorage {
    /// Число самых старых записей, удаление которых по оценке вернёт базу в лимит
    func rowsToDelete(size: Int, count: Int, maxSize: Int) -> Int {
        let bytesPerRow = Double(size) / Double(count)
        let estimate = Double(size - maxSize) / bytesPerRow * Constants.margin

        return min(count, max(1, Int(estimate.rounded(.up))))
    }

    /// Размер файла базы в байтах по числу и размеру страниц
    func databaseSize(_ connection: SQLiteConnection) throws(SQLiteError) -> Int {
        let pages = try connection.query(Constants.pageCount, []) { row in
            return row.integer(.zero)
        }
        let sizes = try connection.query(Constants.pageSize, []) { row in
            return row.integer(.zero)
        }

        return Int((pages.first ?? .zero) * (sizes.first ?? .zero))
    }

    /// Число записей в таблице
    func entriesCount(_ connection: SQLiteConnection) throws(SQLiteError) -> Int {
        let counts = try connection.query(Constants.countEntries, []) { row in
            return row.integer(.zero)
        }

        return Int(counts.first ?? .zero)
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Удаление записей старше даты
        static let deleteOlder = "DELETE FROM entries WHERE date < ?"

        /// Удаление заданного числа самых старых записей
        static let deleteOldest = """
            DELETE FROM entries WHERE rowid IN \
            (SELECT rowid FROM entries ORDER BY date ASC, rowid ASC LIMIT ?)
            """

        /// Подсчёт всех записей
        static let countEntries = "SELECT COUNT(*) FROM entries"

        /// Число страниц базы
        static let pageCount = "PRAGMA page_count"

        /// Размер страницы базы в байтах
        static let pageSize = "PRAGMA page_size"

        /// Частичное слияние сегментов индекса поиска на шаге удаления
        static let mergeSearchIndex =
            "INSERT INTO entries_fts(entries_fts, rank) VALUES('merge', 500)"

        /// Полное слияние сегментов индекса поиска с выбрасыванием удалённых записей
        static let optimizeSearchIndex = "INSERT INTO entries_fts(entries_fts) VALUES('optimize')"

        /// Возврат свободных страниц системе
        static let incrementalVacuum = "PRAGMA incremental_vacuum"

        /// Перенос журнала WAL в файл базы и его усечение
        static let checkpoint = "PRAGMA wal_checkpoint(TRUNCATE)"

        /// Наибольшее число шагов удаления за один проход
        static let maxIterations = 5

        /// Запас к оценке числа удаляемых записей, 10 процентов
        static let margin = 1.1
    }
}
