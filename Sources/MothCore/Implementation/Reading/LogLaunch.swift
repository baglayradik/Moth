import Foundation

/// Запуск приложения, о котором есть запись в журнале
package struct LogLaunch: Identifiable, Hashable, Sendable {
    /// Идентификатор запуска
    package let id: UUID

    /// Время записи о запуске
    package let date: Date

    /// Метаданные записи о запуске: версия и сборка приложения, ОС и устройство
    package let metadata: [String: String]

    /// Версия приложения
    package var appVersion: String? {
        return self.metadata[LaunchInfo.appVersionKey]
    }

    /// Номер сборки приложения
    package var build: String? {
        return self.metadata[LaunchInfo.buildKey]
    }
}
