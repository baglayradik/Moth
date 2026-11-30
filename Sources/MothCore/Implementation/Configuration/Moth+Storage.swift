import Foundation

extension Moth {
    /// Where log entries are stored
    public struct Storage: Sendable {
        /// Storage kind with its parameters
        let kind: Kind

        /// SQLite database in the directory, Application Support by default
        public static func sqlite(directory: URL? = nil) -> Moth.Storage {
            return Moth.Storage(kind: Kind.sqlite(directory: directory))
        }

        /// In-memory array that keeps the newest entries up to the limit
        public static func inMemory(limit: Int) -> Moth.Storage {
            return Moth.Storage(kind: Kind.inMemory(limit: limit))
        }
    }
}

// MARK: - Kind

extension Moth.Storage {
    /// Storage kind, hidden from the app so new kinds do not break its code
    enum Kind: Sendable {
        /// SQLite database in the directory, nil for the default directory
        case sqlite(directory: URL?)

        /// In-memory array limited by the number of entries
        case inMemory(limit: Int)
    }
}
