/// Назначение записей категории, значения хранятся в UserDefaults и заданы явно
public struct LogOutput: RawRepresentable, Hashable, Sendable {
    /// Хранилище записей и получатели вроде Crashlytics
    public static let storage = LogOutput(rawValue: "storage")

    /// Консоль Xcode и Console.app через os.Logger
    public static let console = LogOutput(rawValue: "console")

    /// Имя назначения, под ним сохраняется настройка категории
    public let rawValue: String

    /// Создаёт назначение по имени
    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}
