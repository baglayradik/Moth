import Foundation

extension Moth {
    /// Настройки библиотеки, задаются один раз при создании `Moth`
    public struct Configuration: Sendable {
        /// Наибольший размер текстового поля по умолчанию, 32 КБ
        public static let defaultMaxFieldSize = 32 * 1024

        /// Порог медленного сетевого запроса по умолчанию, 1 секунда
        public static let defaultSlowRequestThreshold: TimeInterval = 1

        /// Где хранятся записи
        public var storage: Moth.Storage

        /// Лимиты хранения
        public var retention: Moth.Retention

        /// Наименьший уровень записи, которая попадает в лог
        public var minimumLevel: LogLevel

        /// Правила маскирования, nil выключает маскирование
        public var masking: Moth.Masking?

        /// Получатели записей
        public var sinks: [any LogSink]

        /// Категории приложения, которые показываются в настройках
        public var categories: [LogCategory]

        /// Метаданные приложения для записи о запуске
        public var launchMetadata: [String: String]

        /// Наибольший размер одного текстового поля записи в байтах UTF-8
        public var maxFieldSize: Int

        /// Набор UserDefaults для настроек категорий, nil – стандартный
        public var settingsSuiteName: String?

        /// Порог медленного запроса в секундах, неверное значение заменяется умолчанием
        public var slowRequestThreshold: TimeInterval

        /// Часовой пояс времени записей в просмотрщике и выгрузке, на устройстве его можно сменить
        public var timeZone: TimeZone

        /// Создаёт настройки, по умолчанию SQLite на 7 дней и 50 МБ, уровень info и единый журнал
        public init(
            storage: Moth.Storage = Moth.Storage.sqlite(),
            retention: Moth.Retention = Moth.Retention.defaultLimits,
            minimumLevel: LogLevel = LogLevel.info,
            masking: Moth.Masking? = Moth.Masking(),
            sinks: [any LogSink] = [OSLogSink()],
            categories: [LogCategory] = [],
            launchMetadata: [String: String] = [:],
            maxFieldSize: Int = Configuration.defaultMaxFieldSize,
            settingsSuiteName: String? = nil,
            slowRequestThreshold: TimeInterval = Configuration.defaultSlowRequestThreshold,
            timeZone: TimeZone = TimeZone.current
        ) {
            self.storage = storage
            self.retention = retention
            self.minimumLevel = minimumLevel
            self.masking = masking
            self.sinks = sinks
            self.categories = categories
            self.launchMetadata = launchMetadata
            self.maxFieldSize = maxFieldSize
            self.settingsSuiteName = settingsSuiteName
            self.slowRequestThreshold = slowRequestThreshold
            self.timeZone = timeZone
        }
    }
}
