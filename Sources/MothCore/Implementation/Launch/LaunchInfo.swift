import Foundation

/// Сведения о приложении и устройстве для записи о запуске
enum LaunchInfo {
    /// Сообщение записи о запуске
    static let message = "App launched"

    /// Ключ версии приложения в сведениях о запуске
    static let appVersionKey = "app_version"

    /// Ключ сборки приложения в сведениях о запуске
    static let buildKey = "build"

    /// Признак записи о запуске приложения
    static func isLaunchEntry(_ entry: LogEntry) -> Bool {
        return entry.category == .lifecycle && entry.message == LaunchInfo.message
    }

    /// Сведения о запуске: версия и сборка приложения, версия ОС и модель устройства
    /// Версия и сборка берутся из Info.plist, а при отсутствии значения ключ не пишется
    /// - parameter info: Содержимое Info.plist приложения
    static func values(info: [String: Any]? = Bundle.main.infoDictionary) -> [String: String] {
        var values = [
            Constants.osKey: LaunchInfo.operatingSystem(),
            Constants.deviceKey: LaunchInfo.deviceModel(),
        ]
        values[LaunchInfo.appVersionKey] = info?[Constants.shortVersionKey] as? String
        values[LaunchInfo.buildKey] = info?[Constants.bundleVersionKey] as? String

        return values
    }

    /// Строковые сведения из нагрузки записи о запуске, nil – в нагрузке нет JSON-объекта
    /// - parameter entry: Запись о запуске
    static func info(of entry: LogEntry) -> [String: String]? {
        guard case let LogValue.object(object)? = entry.payload?.value else {
            return nil
        }

        return object.compactMapValues { value in
            guard case let LogValue.string(text) = value else {
                return nil
            }

            return text
        }
    }
}

// MARK: - Система и устройство

private extension LaunchInfo {
    /// Имя и версия ОС, например iOS 17.2, нулевая патч-версия не пишется
    static func operatingSystem() -> String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        var numbers = [version.majorVersion, version.minorVersion]

        if version.patchVersion != .zero {
            numbers.append(version.patchVersion)
        }

        let versionText = numbers
            .map { number in return String(number) }
            .joined(separator: Constants.versionSeparator)

        return LaunchInfo.platformName + Constants.nameSeparator + versionText
    }

    /// Имя платформы
    static var platformName: String {
        #if os(macOS)
        return Constants.macOSName
        #else
        return Constants.iOSName
        #endif
    }

    /// Модель устройства, на симуляторе – модель, которую он изображает
    static func deviceModel() -> String {
        guard let model = ProcessInfo.processInfo.environment[Constants.simulatorModelKey] else {
            return LaunchInfo.machineName()
        }

        return model
    }

    /// Идентификатор железа из uname, например iPhone15,2
    static func machineName() -> String {
        var system = utsname()
        uname(&system)

        return withUnsafeBytes(of: &system.machine) { buffer in
            let bytes = buffer.prefix { byte in return byte != .zero }

            return String(decoding: bytes, as: UTF8.self)
        }
    }
}

// MARK: - Константы

private extension LaunchInfo {
    enum Constants {
        /// Ключ версии ОС в сведениях о запуске
        static let osKey = "os"

        /// Ключ модели устройства в сведениях о запуске
        static let deviceKey = "device"

        /// Ключ версии приложения в Info.plist
        static let shortVersionKey = "CFBundleShortVersionString"

        /// Ключ сборки приложения в Info.plist
        static let bundleVersionKey = "CFBundleVersion"

        /// Переменная окружения симулятора с моделью устройства
        static let simulatorModelKey = "SIMULATOR_MODEL_IDENTIFIER"

        /// Имя macOS
        static let macOSName = "macOS"

        /// Имя iOS
        static let iOSName = "iOS"

        /// Разделитель имени ОС и версии
        static let nameSeparator = " "

        /// Разделитель чисел версии
        static let versionSeparator = "."
    }
}
