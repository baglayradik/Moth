import Foundation

extension Moth {
    /// Где хранятся записи лога
    public struct Storage: Sendable {
        /// Вид хранилища с его параметрами
        let kind: Kind

        /// База SQLite в каталоге, по умолчанию в Application Support
        public static func sqlite(directory: URL? = nil) -> Moth.Storage {
            return Moth.Storage(kind: Kind.sqlite(directory: directory))
        }

        /// Массив в памяти с самыми новыми записями, не больше лимита
        public static func inMemory(limit: Int) -> Moth.Storage {
            return Moth.Storage(kind: Kind.inMemory(limit: limit))
        }
    }
}

// MARK: - Вид хранилища

extension Moth.Storage {
    /// Вид хранилища, закрыт от приложения, чтобы новые виды не ломали его код
    enum Kind: Sendable {
        /// База SQLite в каталоге, nil – каталог по умолчанию
        case sqlite(directory: URL?)

        /// Массив в памяти с лимитом числа записей
        case inMemory(limit: Int)
    }
}
