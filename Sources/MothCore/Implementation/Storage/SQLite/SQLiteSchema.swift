/// Log database schema and its migrations by PRAGMA user_version
enum SQLiteSchema {
    /// Current schema version
    static let version = 1

    /// Creates tables in a new database and leaves a current-version database unchanged
    static func migrate(_ connection: SQLiteConnection) throws(SQLiteError) {
        let versions = try connection.query(Constants.readVersion, []) { row in
            return row.integer(.zero)
        }

        guard versions.first ?? .zero < SQLiteSchema.version else {
            return
        }

        // auto_vacuum takes effect only when set before the first table is created
        try connection.execute(Constants.newDatabasePragmas)
        try connection.transaction { () throws(SQLiteError) in
            try connection.execute(Constants.version1)
            try connection.execute(Constants.writeVersion)
        }
    }
}

// MARK: - Constants

private extension SQLiteSchema {
    enum Constants {
        /// Reads the schema version
        static let readVersion = "PRAGMA user_version"

        /// Writes the current schema version
        static let writeVersion = "PRAGMA user_version = \(SQLiteSchema.version)"

        /// New database settings applied before creating tables
        static let newDatabasePragmas = """
            PRAGMA auto_vacuum = INCREMENTAL;
            PRAGMA journal_mode = WAL;
            """

        /// Schema version 1 tables, indexes and trigger, seq is an explicit rowid that VACUUM keeps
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
