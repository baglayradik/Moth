/// Схема базы лога и её миграции по PRAGMA user_version
enum SQLiteSchema {
    /// Текущая версия схемы
    static let version = 1

    /// Создаёт таблицы в новой базе, базу текущей версии не меняет
    static func migrate(_ connection: SQLiteConnection) throws(SQLiteError) {
        let versions = try connection.query(Constants.readVersion, []) { row in
            return row.integer(.zero)
        }

        guard versions.first ?? .zero < SQLiteSchema.version else {
            return
        }

        // auto_vacuum действует, только если задан до создания первой таблицы
        try connection.execute(Constants.newDatabasePragmas)
        try connection.transaction { () throws(SQLiteError) in
            try connection.execute(Constants.version1)
            try connection.execute(Constants.writeVersion)
        }
    }
}

// MARK: - Константы

private extension SQLiteSchema {
    enum Constants {
        /// Чтение версии схемы
        static let readVersion = "PRAGMA user_version"

        /// Запись текущей версии схемы
        static let writeVersion = "PRAGMA user_version = \(SQLiteSchema.version)"

        /// Настройки новой базы до создания таблиц
        static let newDatabasePragmas = """
            PRAGMA auto_vacuum = INCREMENTAL;
            PRAGMA journal_mode = WAL;
            """

        /// Таблицы, индексы и триггер схемы версии 1, seq – явный rowid, его не меняет даже VACUUM
        static let version1 = """
            CREATE TABLE entries (
                seq INTEGER PRIMARY KEY,
                id TEXT NOT NULL UNIQUE,
                date REAL NOT NULL,
                launch_id TEXT NOT NULL,
                level INTEGER NOT NULL,
                category TEXT NOT NULL,
                payload BLOB NOT NULL,
                duration REAL
            );
            CREATE INDEX entries_date ON entries(date);
            CREATE INDEX entries_category_date ON entries(category, date);
            CREATE INDEX entries_duration ON entries(duration);
            CREATE VIRTUAL TABLE entries_fts USING fts5(search_text, tokenize = 'trigram');
            CREATE TRIGGER entries_fts_delete AFTER DELETE ON entries BEGIN
                DELETE FROM entries_fts WHERE rowid = old.rowid;
            END;
            """
    }
}
