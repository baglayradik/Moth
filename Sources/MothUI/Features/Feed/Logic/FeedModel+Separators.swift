#if os(iOS)
import Foundation
import MothCore

// MARK: - Разделители запусков

extension FeedModel {
    /// Заголовок секции запуска: версия со сборкой и дата запуска
    struct LaunchSeparator: Equatable {
        /// Версия и сборка, nil – запуск неизвестен или версии в нём нет
        let version: String?

        /// Дата записи о запуске, у неизвестного запуска – дата первой записи секции
        let date: Date
    }

    /// Разделители запусков по идентификатору записи, перед которой они стоят
    static func launchSeparators(
        in items: [LogEntry],
        launches: [UUID: LogLaunch]
    ) -> [UUID: LaunchSeparator] {
        var separators: [UUID: LaunchSeparator] = [:]

        for (index, entry) in items.enumerated() {
            guard index == .zero || items[index - 1].launchID != entry.launchID else {
                continue
            }

            let launch = launches[entry.launchID]

            separators[entry.id] = LaunchSeparator(
                version: FeedModel.version(of: launch),
                date: launch?.date ?? entry.date
            )
        }

        return separators
    }
}

// MARK: - Версия запуска

extension FeedModel {
    /// Версия и сборка запуска, nil – запуск неизвестен или в нём нет ни того, ни другого
    nonisolated static func version(of launch: LogLaunch?) -> String? {
        let build = launch?.build.map { build in return "(\(build))" }
        let parts = [launch?.appVersion, build].compactMap { part in return part }

        guard parts.isEmpty == false else {
            return nil
        }

        return parts.joined(separator: Constants.titleSeparator)
    }
}

// MARK: - Константы

private extension FeedModel {
    enum Constants {
        /// Разделитель версии и сборки в заголовке запуска
        static let titleSeparator = " "
    }
}
#endif
