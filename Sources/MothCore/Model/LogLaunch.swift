import Foundation

/// Запуск приложения, о котором есть запись в журнале
public struct LogLaunch: Identifiable, Hashable, Sendable {
    /// Идентификатор запуска
    public let id: UUID

    /// Время записи о запуске
    public let date: Date

    /// Метаданные записи о запуске: версия и сборка приложения, ОС и устройство
    public let metadata: [String: String]

    /// Версия приложения
    public var appVersion: String? {
        return self.metadata[LaunchInfo.appVersionKey]
    }

    /// Номер сборки приложения
    public var build: String? {
        return self.metadata[LaunchInfo.buildKey]
    }
}
