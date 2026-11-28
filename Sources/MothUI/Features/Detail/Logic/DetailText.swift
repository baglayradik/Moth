#if os(iOS)
import Foundation
import MothCore

/// Тексты карточки записи
enum DetailText {
    /// Размер по основанию 1024 как в HTML-экспорте, байты целым числом, единица после округления
    nonisolated static func size(_ bytes: Int, locale: Locale? = nil) -> String {
        let numbers = locale ?? Locale.current

        if bytes < Constants.unitBase {
            let format = DetailText.text(Constants.bytesKey, locale: locale)

            return String(format: format, locale: numbers, bytes)
        }

        let kilobytes = DetailText.roundedToTenths(Double(bytes) / Double(Constants.unitBase))

        if kilobytes < Double(Constants.unitBase) {
            let format = DetailText.text(Constants.kilobytesKey, locale: locale)

            return String(format: format, locale: numbers, kilobytes)
        }

        let megabytes = Double(bytes) / Double(Constants.unitBase * Constants.unitBase)
        let format = DetailText.text(Constants.megabytesKey, locale: locale)

        return String(format: format, locale: numbers, megabytes)
    }

    /// Схема, хост и порт адреса без пути, при адресе без хоста – сам адрес
    nonisolated static func origin(of url: String) -> String {
        guard
            let components = URLComponents(string: url),
            let scheme = components.scheme,
            let host = components.host,
            host.isEmpty == false
        else {
            return url
        }

        let origin = scheme + Constants.schemeSeparator + host

        guard let port = components.port else {
            return origin
        }

        return origin + Constants.colon + String(port)
    }

    /// Имя файла без папок и строка, «PaymentService.swift:88»
    nonisolated static func source(_ source: LogSource) -> String {
        let file = (source.file as NSString).lastPathComponent

        return file + Constants.colon + String(source.line)
    }

    /// Версия и сборка как в разделителе ленты, затем дата и время запуска, без них – только дата
    @MainActor static func launch(_ launch: LogLaunch, timeZone: TimeZone) -> String {
        let date = TimeFormatter(date: launch.date, timeZone: timeZone).dateShortTime

        guard let version = FeedModel.version(of: launch) else {
            return date
        }

        return version + Constants.joiner + date
    }

    /// Заголовок с дополнением через точку, «Тело · 38 Б»
    nonisolated static func joined(_ title: String, _ detail: String) -> String {
        return title + Constants.joiner + detail
    }

    /// Дата в формате языка системы и время с миллисекундами как в строке ленты
    @MainActor static func fullDate(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = TimeFormatter(date: date, timeZone: timeZone)

        return formatter.day + Constants.space + formatter.entry
    }
}

// MARK: - Помощники

private extension DetailText {
    /// Округляет до десятых, чтобы единица выбиралась по показанному числу
    nonisolated static func roundedToTenths(_ value: Double) -> Double {
        return (value * Constants.tenths).rounded() / Constants.tenths
    }

    /// Строка на языке локали, nil – язык системы
    nonisolated static func text(_ key: String, locale: Locale?) -> String {
        return locale.map { locale in
            return Strings.text(key, locale: locale)
        } ?? Strings.text(key)
    }
}

// MARK: - Константы

private extension DetailText {
    enum Constants {
        /// Основание единиц размера
        static let unitBase = 1024

        /// Множитель округления до десятых
        static let tenths = 10.0

        /// Ключ формата байтов
        static let bytesKey = "size.bytes"

        /// Ключ формата килобайтов
        static let kilobytesKey = "size.kilobytes"

        /// Ключ формата мегабайтов
        static let megabytesKey = "size.megabytes"

        /// Разделитель схемы и хоста
        static let schemeSeparator = "://"

        /// Разделитель хоста и порта, файла и строки
        static let colon = ":"

        /// Разделитель частей подписи
        static let joiner = " · "

        /// Пробел между датой и временем
        static let space = " "
    }
}
#endif
