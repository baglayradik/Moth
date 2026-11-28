import Foundation

// MARK: - Открытие базы

extension SQLiteLogStorage {
    /// Открытое соединение, при первом обращении создаёт каталог, открывает и размечает базу
    func openedConnection() throws(SQLiteError) -> SQLiteConnection {
        if let connection = self.connection {
            return connection
        }

        let url = self.databaseURL
        self.prepareDirectory()

        let connection = try SQLiteConnection(url: url)
        try SQLiteSchema.migrate(connection)
        // С WAL база остаётся целой, при отключении питания теряется лишь последняя транзакция
        try connection.execute(Constants.synchronousNormal)
        self.protectItem(at: url)
        self.connection = connection

        return connection
    }

    /// Адрес файла базы в каталоге хранилища
    var databaseURL: URL {
        return self.directory.appending(path: SQLiteLogStorage.fileName)
    }
}

// MARK: - Каталог и защита

private extension SQLiteLogStorage {
    /// Создаёт каталог, если его нет, исключает его из резервной копии и задаёт ему защиту
    func prepareDirectory() {
        try? FileManager.default.createDirectory(
            at: self.directory,
            withIntermediateDirectories: true
        )

        var directory = self.directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? directory.setResourceValues(values)

        self.protectItem(at: self.directory)
    }

    /// Задаёт защиту до первой разблокировки устройства, на macOS её нет и ошибка игнорируется
    func protectItem(at url: URL) {
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: url.path(percentEncoded: false)
        )
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Обычная синхронизация с диском, достаточная для режима WAL
        static let synchronousNormal = "PRAGMA synchronous = NORMAL"
    }
}
