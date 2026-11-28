import Foundation
import SQLite3

/// Соединение с базой SQLite, им владеет один актор
final class SQLiteConnection {
    /// Указатель на открытую базу
    private let database: OpaquePointer

    /// Признак закрытого соединения, после закрытия соединением не пользуются
    private var isClosed = false

    /// Команды, подготовленные один раз для многократного выполнения, по тексту команды
    private var cachedStatements: [String: OpaquePointer] = [:]

    /// Открывает базу по адресу файла и создаёт её, если файла нет
    init(url: URL) throws(SQLiteError) {
        var database: OpaquePointer?
        let code = sqlite3_open_v2(
            url.path(percentEncoded: false),
            &database,
            SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE,
            nil
        )

        guard code == SQLITE_OK, let database else {
            let error = SQLiteError(code: code, database: database)
            // SQLite выделяет соединение и при ошибке открытия, поэтому его нужно закрыть
            sqlite3_close_v2(database)
            throw error
        }

        self.database = database
        // Пока другое соединение держит замок, запись ждёт его, а не сразу падает с SQLITE_BUSY
        sqlite3_busy_timeout(database, Constants.busyTimeout)
    }

    deinit {
        self.close()
    }

    /// Закрывает базу сразу, не дожидаясь освобождения соединения
    func close() {
        guard self.isClosed == false else {
            return
        }

        self.isClosed = true
        self.cachedStatements.values.forEach { statement in sqlite3_finalize(statement) }
        self.cachedStatements.removeAll()
        sqlite3_close_v2(self.database)
    }

    /// Номер строки, вставленной последней
    var lastInsertRowID: Int64 {
        return sqlite3_last_insert_rowid(self.database)
    }

    /// Сколько строк изменила последняя команда
    var changes: Int {
        return Int(sqlite3_changes(self.database))
    }

    /// Выполняет одну или несколько команд без параметров
    func execute(_ sql: String) throws(SQLiteError) {
        try self.check(sqlite3_exec(self.database, sql, nil, nil, nil))
    }

    /// Выполняет команду с параметрами, которая не возвращает строк
    func run(_ sql: String, _ values: [SQLiteValue]) throws(SQLiteError) {
        let statement = try self.prepared(sql, values)
        defer { sqlite3_finalize(statement) }

        try self.check(sqlite3_step(statement), expected: SQLITE_DONE)
    }

    /// Выполняет команду с параметрами, подготовленную один раз и сохранённую до закрытия
    func runCached(_ sql: String, _ values: [SQLiteValue]) throws(SQLiteError) {
        let statement = try self.cachedStatement(sql)
        defer {
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)
        }

        try self.bind(values, to: statement)
        try self.check(sqlite3_step(statement), expected: SQLITE_DONE)
    }

    /// Выполняет запрос с параметрами и превращает каждую строку результата в значение
    func query<T>(
        _ sql: String,
        _ values: [SQLiteValue],
        row: (SQLiteRow) -> T
    ) throws(SQLiteError) -> [T] {
        let statement = try self.prepared(sql, values)
        defer { sqlite3_finalize(statement) }

        var rows: [T] = []

        while true {
            let code = sqlite3_step(statement)

            guard code == SQLITE_ROW else {
                try self.check(code, expected: SQLITE_DONE)

                return rows
            }

            rows.append(row(SQLiteRow(statement: statement)))
        }
    }

    /// Выполняет действия в одной транзакции и откатывает её при ошибке
    func transaction(_ body: () throws(SQLiteError) -> Void) throws(SQLiteError) {
        try self.execute(Constants.begin)

        do throws(SQLiteError) {
            try body()
            try self.execute(Constants.commit)
        } catch {
            // Ошибка отката не должна скрыть исходную ошибку
            try? self.execute(Constants.rollback)
            throw error
        }
    }
}

// MARK: - Команды

private extension SQLiteConnection {
    /// Готовит команду и привязывает к ней параметры по порядку
    func prepared(_ sql: String, _ values: [SQLiteValue]) throws(SQLiteError) -> OpaquePointer {
        let statement = try self.preparedStatement(sql)

        do throws(SQLiteError) {
            try self.bind(values, to: statement)
        } catch {
            sqlite3_finalize(statement)
            throw error
        }

        return statement
    }

    /// Сохранённая подготовленная команда, при первом обращении готовит её
    func cachedStatement(_ sql: String) throws(SQLiteError) -> OpaquePointer {
        if let statement = self.cachedStatements[sql] {
            return statement
        }

        let statement = try self.preparedStatement(sql)
        self.cachedStatements[sql] = statement

        return statement
    }

    /// Готовит команду без параметров
    func preparedStatement(_ sql: String) throws(SQLiteError) -> OpaquePointer {
        var statement: OpaquePointer?
        try self.check(sqlite3_prepare_v2(
            self.database,
            sql,
            Constants.nullTerminatedLength,
            &statement,
            nil
        ))

        guard let statement else {
            // Пустой текст команды не даёт команды
            throw SQLiteError(code: SQLITE_MISUSE, database: self.database)
        }

        return statement
    }

    /// Привязывает параметры к команде по порядку
    func bind(_ values: [SQLiteValue], to statement: OpaquePointer) throws(SQLiteError) {
        for (offset, value) in values.enumerated() {
            let code = value.bind(to: statement, at: Int32(offset + Constants.firstParameterIndex))

            guard code == SQLITE_OK else {
                throw SQLiteError(code: code, database: self.database)
            }
        }
    }

    /// Бросает ошибку, если код результата не совпал с ожидаемым
    func check(_ code: Int32, expected: Int32 = SQLITE_OK) throws(SQLiteError) {
        guard code == expected else {
            throw SQLiteError(code: code, database: self.database)
        }
    }
}

// MARK: - Константы

private extension SQLiteConnection {
    enum Constants {
        /// Начало транзакции
        static let begin = "BEGIN"

        /// Фиксация транзакции
        static let commit = "COMMIT"

        /// Откат транзакции
        static let rollback = "ROLLBACK"

        /// Длина текста команды, которую SQLite определяет по нулевому символу
        static let nullTerminatedLength: Int32 = -1

        /// Номер первого параметра команды в SQLite
        static let firstParameterIndex = 1

        /// Сколько миллисекунд ждать занятую базу
        static let busyTimeout: Int32 = 2000
    }
}
