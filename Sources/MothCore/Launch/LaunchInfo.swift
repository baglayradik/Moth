import Foundation

/// Сведения о приложении и устройстве для записи о запуске
enum LaunchInfo {
    /// Сообщение записи о запуске
    static let message = "App launched"

    /// Ключ версии приложения в метаданных записи о запуске
    static let appVersionKey = "app_version"

    /// Ключ сборки приложения в метаданных записи о запуске
    static let buildKey = "build"

    /// Признак записи о запуске приложения
    static func isLaunchEntry(_ entry: LogEntry) -> Bool {
        return entry.category == .lifecycle && entry.message == LaunchInfo.message
    }

    /// Метаданные записи о запуске: версия и сборка приложения, версия ОС и модель устройства
    static func metadata() -> [String: String] {
        return [
            LaunchInfo.appVersionKey: LaunchInfo.bundleValue(forKey: Constants.shortVersionKey),
            LaunchInfo.buildKey: LaunchInfo.bundleValue(forKey: Constants.bundleVersionKey),
            Constants.osKey: LaunchInfo.operatingSystem(),
            Constants.deviceKey: LaunchInfo.deviceModel(),
        ]
    }
}

// MARK: - Приложение

private extension LaunchInfo {
    /// Строковое значение из Info.plist приложения, без значения – unknown
    static func bundleValue(forKey key: String) -> String {
        return Bundle.main.infoDictionary?[key] as? String ?? Constants.unknown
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
        /// Ключ версии ОС в метаданных
        static let osKey = "os"

        /// Ключ модели устройства в метаданных
        static let deviceKey = "device"

        /// Ключ версии приложения в Info.plist
        static let shortVersionKey = "CFBundleShortVersionString"

        /// Ключ сборки приложения в Info.plist
        static let bundleVersionKey = "CFBundleVersion"

        /// Переменная окружения симулятора с моделью устройства
        static let simulatorModelKey = "SIMULATOR_MODEL_IDENTIFIER"

        /// Значение, если сведения недоступны
        static let unknown = "unknown"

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
