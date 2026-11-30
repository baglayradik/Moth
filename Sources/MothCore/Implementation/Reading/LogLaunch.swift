import Foundation

/// Запуск приложения, о котором есть запись в журнале
package struct LogLaunch: Identifiable, Hashable, Sendable {
    /// Идентификатор запуска
    package let id: UUID

    /// Время записи о запуске
    package let date: Date

    /// Сведения о запуске: версия и сборка приложения, ОС, устройство и значения приложения
    package let info: [String: String]

    /// Версия приложения
    package var appVersion: String? {
        return self.info[LaunchInfo.appVersionKey]
    }

    /// Номер сборки приложения
    package var build: String? {
        return self.info[LaunchInfo.buildKey]
    }
}
