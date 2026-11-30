#if os(iOS)
import Foundation
import MothCore

/// Общие фабрики и ожидание для тестов MothUI
enum Fixtures {
    /// Создаёт логгер без получателей с уровнем debug и своими настройками, по умолчанию в памяти
    static func makeMoth(
        suite: String,
        storage: Moth.Storage = Moth.Storage.inMemory(limit: Constants.storageLimit)
    ) -> Moth {
        let configuration = Moth.Configuration(
            storage: storage,
            minimumLevel: LogLevel.debug,
            masking: nil,
            sinks: [],
            settingsSuiteName: suite
        )

        return Moth(configuration: configuration)
    }

    /// Пишет заданное число записей с номером в сообщении
    static func log(
        _ count: Int,
        into moth: Moth,
        level: LogLevel = LogLevel.info,
        prefix: String = Constants.messagePrefix
    ) {
        for index in 0..<count {
            moth.log(level: level, message: "\(prefix) \(index)")
        }
    }

    /// Опрашивает условие на main, пока оно не выполнится или не выйдет таймаут
    @MainActor
    static func waitUntil(_ condition: () -> Bool) async throws -> Bool {
        let deadline = Date().addingTimeInterval(Constants.timeout)

        while condition() == false {
            guard Date() < deadline else {
                return false
            }

            try await Task.sleep(nanoseconds: Constants.pollInterval)
        }

        return true
    }
}

// MARK: - Константы

extension Fixtures {
    enum Constants {
        /// Префикс имени набора UserDefaults, к нему добавляется UUID теста
        static let suitePrefix = "MothUITests."

        /// Лимит хранилища в памяти, больше любого теста
        static let storageLimit = 10_000

        /// Префикс сообщения записей
        static let messagePrefix = "Entry"

        /// Задержка поиска и обновления модели в тестах
        static let delay: TimeInterval = 0.01

        /// Сколько ждать результата
        static let timeout: TimeInterval = 10

        /// Пауза между опросами состояния в наносекундах
        static let pollInterval: UInt64 = 10_000_000
    }
}
#endif
