#if os(iOS)
import MothCore
import SwiftUI

/// Модель экрана настроек
@MainActor
final class SettingsModel: ObservableObject {
    /// Категории, для которых показаны настройки
    @Published private(set) var categories: [LogCategory]

    /// Снимок числа записей по категориям на открытии экрана и после очистки, не живой
    @Published private(set) var counts: [LogCategory: Int] = [:]

    /// Действующие лимиты хранения
    @Published private(set) var retention: LogRetention

    /// Занятый журналом размер в байтах, nil – не считается или ещё не прочитан
    @Published private(set) var usedSize: Int?

    /// Логгер, настройки и записи которого меняет экран
    private let store: any LogStore

    /// Создаёт модель по логгеру
    init(store: any LogStore) {
        self.store = store
        self.categories = store.categories
        self.retention = store.retention
    }

    /// Перечитывает список категорий и число записей каждой из логгера
    func reload() async throws {
        let categories = self.store.categories
        var counts = [LogCategory: Int]()

        for category in categories {
            counts[category] = try await self.store.count(
                matching: LogQuery(categories: [category])
            )
        }

        self.categories = categories
        self.counts = counts
        self.usedSize = await self.store.storageSize()
    }

    /// Сохраняет возраст записей, удаляет записи старше него и перечитывает счётчики
    func setMaxAge(_ maxAge: TimeInterval?) async throws {
        try await self.setRetention(
            LogRetention(
                maxAge: maxAge.map(LogRetention.Age.seconds),
                maxSize: self.retention.maxSize
            )
        )
    }

    /// Сохраняет размер журнала, удаляет самые старые записи сверх него и перечитывает счётчики
    func setMaxSize(_ maxSize: Int?) async throws {
        try await self.setRetention(
            LogRetention(
                maxAge: self.retention.maxAge,
                maxSize: maxSize.map(LogRetention.Size.bytes)
            )
        )
    }

    /// Возвращает, включён ли вывод для категории
    func isEnabled(_ output: LogOutput, for category: LogCategory) -> Bool {
        return self.store.isEnabled(output, for: category)
    }

    /// Сразу записывает переключатель в настройки логгера и обновляет экран
    func setEnabled(_ isEnabled: Bool, output: LogOutput, for category: LogCategory) {
        self.store.setEnabled(isEnabled, output: output, for: category)
        self.objectWillChange.send()
    }

    /// Удаляет из журнала все записи категории и перечитывает счётчики
    func clear(category: LogCategory) async throws {
        try await self.store.clear(matching: LogQuery(categories: [category]))
        try await self.reload()
    }

    /// Заголовок карточки категории «network · 842 записи», до загрузки – только имя
    nonisolated static func title(
        for category: LogCategory,
        count: Int?,
        locale: Locale? = nil
    ) -> String {
        guard let count = count else {
            return category.rawValue
        }

        let format = locale.map { locale in
            return Strings.text(Constants.entriesKey, locale: locale)
        } ?? Strings.text(Constants.entriesKey)
        let entries = String(format: format, locale: locale ?? Locale.current, count)

        return DetailText.joined(category.rawValue, entries)
    }
}

// MARK: - Хранение

extension SettingsModel {
    /// Варианты возраста записей: готовые и текущий, если его среди них нет
    nonisolated static func ageOptions(including current: TimeInterval?) -> [TimeInterval?] {
        return SettingsModel.options(Constants.ages, including: current, isUnlimitedOffered: true)
    }

    /// Варианты размера журнала: готовые и текущий, «без ограничения» – только если он текущий
    nonisolated static func sizeOptions(including current: Int?) -> [Int?] {
        return SettingsModel.options(
            Constants.sizes,
            including: current,
            isUnlimitedOffered: current == nil
        )
    }

    /// Возраст записей полными словами «7 дней»
    nonisolated static func ageText(_ maxAge: TimeInterval?, locale: Locale? = nil) -> String {
        guard let maxAge = maxAge else {
            return Strings.text(Constants.unlimitedKey, locale: locale)
        }

        return DurationFormatter(duration: maxAge, locale: locale).full
    }

    /// Размер журнала «50 МБ», некруглый – с десятыми, nil – «Без ограничения»
    nonisolated static func sizeText(_ maxSize: Int?, locale: Locale? = nil) -> String {
        guard let maxSize = maxSize else {
            return Strings.text(Constants.unlimitedKey, locale: locale)
        }

        guard maxSize > .zero, maxSize % Constants.megabyte == .zero else {
            return DetailText.size(maxSize, locale: locale)
        }

        return String(
            format: Strings.text(Constants.megabytesKey, locale: locale),
            locale: locale ?? Locale.current,
            maxSize / Constants.megabyte
        )
    }

    /// Подпись «Занято 1,2 МБ из 50 МБ», без лимита размера – «Занято 1,2 МБ»
    nonisolated static func usedText(_ used: Int, limit: Int?, locale: Locale? = nil) -> String {
        let usedSize = DetailText.size(used, locale: locale)

        guard let limit = limit else {
            return String(
                format: Strings.text(Constants.usedUnlimitedKey, locale: locale),
                usedSize
            )
        }

        return String(
            format: Strings.text(Constants.usedKey, locale: locale),
            usedSize,
            SettingsModel.sizeText(limit, locale: locale)
        )
    }
}

// MARK: - Часовой пояс

extension SettingsModel {
    /// Идентификаторы поясов меню: из конфигурации, системный, UTC и выбранный, без повторов
    func timeZoneOptions(selected: TimeZone) -> [String] {
        return SettingsModel.timeZoneOptions(
            configured: self.store.configuredTimeZone,
            selected: selected
        )
    }

    /// Идентификаторы поясов меню без повторов, порядок – конфигурация, система, UTC, выбранный
    nonisolated static func timeZoneOptions(
        configured: TimeZone,
        selected: TimeZone,
        system: TimeZone = TimeZone.current
    ) -> [String] {
        let identifiers = [configured, system, SettingsModel.utc, selected].map { zone in
            return zone.identifier
        }
        var seen = Set<String>()

        return identifiers.filter { identifier in return seen.insert(identifier).inserted }
    }

    /// Название пояса в меню: «Системный», «UTC» или идентификатор, `Europe/Moscow`
    nonisolated static func timeZoneTitle(
        _ identifier: String,
        locale: Locale? = nil,
        system: TimeZone = TimeZone.current
    ) -> String {
        if identifier == system.identifier {
            return Strings.text(Constants.deviceTimeZoneKey, locale: locale)
        }

        if identifier == SettingsModel.utc.identifier {
            return Strings.text(Constants.utcTimeZoneKey, locale: locale)
        }

        return identifier
    }
}

// MARK: - Помощники

private extension SettingsModel {
    /// Всемирное координированное время, Foundation называет его GMT
    nonisolated static let utc = TimeZone(secondsFromGMT: .zero) ?? TimeZone.current

    /// Сохраняет лимиты, ждёт чистки по ним и перечитывает счётчики и занятый размер
    func setRetention(_ retention: LogRetention) async throws {
        self.retention = retention
        await self.store.setRetention(retention)
        try await self.reload()
    }

    /// Готовые значения по возрастанию с текущим, «без ограничения» в конце
    nonisolated static func options<Value: Comparable>(
        _ presets: [Value],
        including current: Value?,
        isUnlimitedOffered: Bool
    ) -> [Value?] {
        var values = presets

        if let current = current, values.contains(current) == false {
            values.append(current)
            values.sort()
        }

        let limited = values.map { value -> Value? in return value }

        switch isUnlimitedOffered {
        case true:
            return limited + [nil]

        case false:
            return limited
        }
    }
}

// MARK: - Константы

private extension SettingsModel {
    enum Constants {
        /// Ключ числа записей, склоняется
        static let entriesKey = "settings.entries"

        /// Ключ значения без ограничения
        static let unlimitedKey = "settings.storage.unlimited"

        /// Ключ размера в целых мегабайтах
        static let megabytesKey = "settings.storage.megabytes"

        /// Ключ занятого размера с лимитом
        static let usedKey = "settings.storage.used"

        /// Ключ системного часового пояса
        static let deviceTimeZoneKey = "settings.timeZone.device"

        /// Ключ UTC
        static let utcTimeZoneKey = "settings.timeZone.utc"

        /// Ключ занятого размера без лимита
        static let usedUnlimitedKey = "settings.storage.usedUnlimited"

        /// Сутки в секундах
        static let day: TimeInterval = 24 * 60 * 60

        /// Мегабайт в байтах
        static let megabyte = 1024 * 1024

        /// Готовые варианты возраста записей: 1, 3, 7 и 30 дней
        static let ages: [TimeInterval] = [1, 3, 7, 30].map { days in return days * day }

        /// Готовые варианты размера журнала: 10, 50, 100 и 250 МБ
        static let sizes: [Int] = [10, 50, 100, 250].map { megabytes in
            return megabytes * megabyte
        }
    }
}
#endif
