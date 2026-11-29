import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Точка входа библиотеки: запись, чтение и настройки лога
public final class Moth: Sendable {
    /// Идентификатор текущего запуска приложения
    public let launchID: UUID

    /// Порог медленного запроса в секундах, уже проверен: всегда конечный и больше нуля
    package let slowRequestThreshold: TimeInterval

    /// Часовой пояс из конфигурации, действует, пока на устройстве не выбран другой
    package let configuredTimeZone: TimeZone

    /// Наименьший уровень записи, которая попадает в лог
    let minimumLevel: LogLevel

    /// Хранилище записей
    let storage: any LogStorage

    /// Настройки вывода по категориям
    let settings: CategorySettings

    /// Лимиты хранения и часовой пояс, выбранные на устройстве
    let preferences: LogPreferences

    /// Назначения записи: хранилище, консоль и назначения получателей
    let outputs: [LogOutput]

    /// Правила маскирования, по ним скрываются записи при выгрузке
    let masking: Moth.Masking?

    /// Очередь записи
    let pipeline: LogPipeline

    /// Текущее время для даты записей, с точностью до миллисекунды
    let now: @Sendable () -> Date

    #if canImport(UIKit)
    /// Наблюдатель доступности защищённых данных, снимается в deinit
    nonisolated(unsafe) private let protectedDataObserver: any NSObjectProtocol
    #endif

    /// Создаёт логгер и ставит в очередь запись о запуске
    public convenience init(configuration: Moth.Configuration = Moth.Configuration()) {
        self.init(configuration: configuration, now: { return Date() })
    }

    /// Создаёт логгер с заданным источником времени
    init(
        configuration: Moth.Configuration,
        now: @escaping @Sendable () -> Date
    ) {
        let storage = Moth.makeStorage(configuration.storage)
        let maxFieldSize = max(configuration.maxFieldSize, Constants.minimumLimit)
        let settings = CategorySettings(
            suiteName: configuration.settingsSuiteName,
            configuredCategories: configuration.categories,
            isConsoleEnabledByDefault: Moth.isConsoleEnabledByDefault
        )

        let preferences = LogPreferences(suiteName: configuration.settingsSuiteName)

        let launchID = UUID()
        // SQLite хранит миллисекунды, без округления прочитанная запись отличалась бы от новой
        let roundedNow: @Sendable () -> Date = { return Moth.wholeMilliseconds(now()) }

        self.launchID = launchID
        let threshold = configuration.slowRequestThreshold
        self.slowRequestThreshold = threshold.isFinite && threshold > .zero
            ? threshold
            : Moth.Configuration.defaultSlowRequestThreshold
        self.configuredTimeZone = configuration.timeZone
        self.minimumLevel = configuration.minimumLevel
        self.storage = storage
        self.settings = settings
        self.preferences = preferences
        self.outputs = [LogOutput.storage, LogOutput.console] + configuration.sinks.map { sink in
            return sink.output
        }
        self.masking = configuration.masking
        self.now = roundedNow
        self.pipeline = LogPipeline(
            storage: storage,
            sinks: configuration.sinks,
            masking: configuration.masking,
            truncator: LogTruncator(maxFieldSize: maxFieldSize),
            settings: settings,
            retention: preferences.retention ?? configuration.retention,
            now: roundedNow,
            launchID: launchID
        )

        #if canImport(UIKit)
        self.protectedDataObserver = Moth.observeProtectedData(reopening: storage)
        #endif

        self.enqueueLaunchEntry(launchMetadata: configuration.launchMetadata)
    }

    deinit {
        #if canImport(UIKit)
        NotificationCenter.default.removeObserver(self.protectedDataObserver)
        #endif
    }
}

// MARK: - Создание

private extension Moth {
    /// Создаёт хранилище по настройке, лимит в памяти не меньше одной записи
    static func makeStorage(_ storage: Moth.Storage) -> any LogStorage {
        switch storage.kind {
        case let .sqlite(directory):
            return SQLiteLogStorage(directory: directory ?? SQLiteLogStorage.defaultDirectory)

        case let .inMemory(limit):
            return InMemoryLogStorage(limit: max(limit, Constants.minimumLimit))
        }
    }

    /// Дата, округлённая до целых миллисекунд от 1970 года, так она точно читается из JSON
    static func wholeMilliseconds(_ date: Date) -> Date {
        let milliseconds = (date.timeIntervalSince1970 * Constants.millisecondsInSecond).rounded()

        return Date(timeIntervalSince1970: milliseconds / Constants.millisecondsInSecond)
    }

    /// Включён ли вывод в консоль, пока настройка категории не сохранена
    static var isConsoleEnabledByDefault: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    #if canImport(UIKit)
    /// Переоткрывает хранилище, когда после разблокировки становятся доступны защищённые файлы
    static func observeProtectedData(reopening storage: any LogStorage) -> any NSObjectProtocol {
        return NotificationCenter.default.addObserver(
            forName: UIApplication.protectedDataDidBecomeAvailableNotification,
            object: nil,
            queue: nil
        ) { _ in
            Task {
                await storage.reopenIfNeeded()
            }
        }
    }
    #endif
}

// MARK: - Константы

private extension Moth {
    enum Constants {
        /// Наименьший допустимый лимит размера поля и хранилища в памяти
        static let minimumLimit = 1

        /// Число миллисекунд в секунде
        static let millisecondsInSecond: TimeInterval = 1000
    }
}
