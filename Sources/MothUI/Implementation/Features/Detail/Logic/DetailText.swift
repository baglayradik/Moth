#if os(iOS)
import Foundation
import MothCore

/// Entry card texts
enum DetailText {
    /// Size in base 1024 as in the HTML export, bytes as an integer, unit chosen after rounding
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

    /// Scheme, host and port of the URL without the path, the URL itself when it has no host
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

    /// File name without folders and the line, "PaymentService.swift:88"
    nonisolated static func source(_ source: LogSource) -> String {
        let file = (source.file as NSString).lastPathComponent

        return file + Constants.colon + String(source.line)
    }

    /// Version and build as in the feed divider plus launch date and time, otherwise only the date
    @MainActor static func launch(_ launch: LogLaunch, timeZone: TimeZone) -> String {
        let date = TimeFormatter(date: launch.date, timeZone: timeZone).dateShortTime

        guard let version = FeedModel.version(of: launch) else {
            return date
        }

        return version + Constants.joiner + date
    }

    /// Title with a suffix after a dot, "Body · 38 B"
    nonisolated static func joined(_ title: String, _ detail: String) -> String {
        return title + Constants.joiner + detail
    }

    /// Date in the system language format and time with milliseconds as in the feed row
    @MainActor static func fullDate(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = TimeFormatter(date: date, timeZone: timeZone)

        return formatter.day + Constants.space + formatter.entry
    }
}

// MARK: - Helpers

private extension DetailText {
    /// Rounds to tenths so the unit is chosen by the displayed number
    nonisolated static func roundedToTenths(_ value: Double) -> Double {
        return (value * Constants.tenths).rounded() / Constants.tenths
    }

    /// String in the locale language, nil means the system language
    nonisolated static func text(_ key: String, locale: Locale?) -> String {
        return locale.map { locale in
            return Strings.text(key, locale: locale)
        } ?? Strings.text(key)
    }
}

// MARK: - Constants

private extension DetailText {
    enum Constants {
        /// Size unit base
        static let unitBase = 1024

        /// Rounding multiplier for tenths
        static let tenths = 10.0

        /// Bytes format key
        static let bytesKey = "size.bytes"

        /// Kilobytes format key
        static let kilobytesKey = "size.kilobytes"

        /// Megabytes format key
        static let megabytesKey = "size.megabytes"

        /// Separator between scheme and host
        static let schemeSeparator = "://"

        /// Separator between host and port, file and line
        static let colon = ":"

        /// Separator between caption parts
        static let joiner = " · "

        /// Space between the date and the time
        static let space = " "
    }
}
#endif
