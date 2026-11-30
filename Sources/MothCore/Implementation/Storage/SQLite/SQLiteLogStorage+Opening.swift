import Foundation

// MARK: - Opening

extension SQLiteLogStorage {
    /// Open connection, creating the directory and opening and migrating the database on first use
    func openedConnection() throws(SQLiteError) -> SQLiteConnection {
        if let connection = self.connection {
            return connection
        }

        let url = self.databaseURL
        self.prepareDirectory()

        let connection = try SQLiteConnection(url: url)
        try SQLiteSchema.migrate(connection)
        // With WAL the database stays intact and a power loss drops only the last transaction
        try connection.execute(Constants.synchronousNormal)
        self.protectItem(at: url)
        self.connection = connection

        return connection
    }

    /// Database file URL in the storage directory
    var databaseURL: URL {
        return self.directory.appendingPathComponent(SQLiteLogStorage.fileName)
    }
}

// MARK: - Directory and Protection

private extension SQLiteLogStorage {
    /// Creates the directory if missing, excludes it from backup and sets its protection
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

    /// Sets protection until first unlock, macOS lacks it and the error is ignored
    func protectItem(at url: URL) {
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: url.path
        )
    }
}

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Normal disk sync, enough for WAL mode
        static let synchronousNormal = "PRAGMA synchronous = NORMAL"
    }
}
