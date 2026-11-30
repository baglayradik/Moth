import Foundation

/// App and device details for the launch entry
enum LaunchInfo {
    /// Message of the launch entry
    static let message = "App launched"

    /// Key of the app version in the launch values
    static let appVersionKey = "app_version"

    /// Key of the app build in the launch values
    static let buildKey = "build"

    /// Whether the entry is the app launch entry
    static func isLaunchEntry(_ entry: LogEntry) -> Bool {
        return entry.category == .lifecycle && entry.message == LaunchInfo.message
    }

    /// Launch values: OS version, device model, and app version and build from Info.plist if set
    /// - parameter info: Contents of the app Info.plist
    static func values(info: [String: Any]? = Bundle.main.infoDictionary) -> [String: String] {
        var values = [
            Constants.osKey: LaunchInfo.operatingSystem(),
            Constants.deviceKey: LaunchInfo.deviceModel(),
        ]
        values[LaunchInfo.appVersionKey] = info?[Constants.shortVersionKey] as? String
        values[LaunchInfo.buildKey] = info?[Constants.bundleVersionKey] as? String

        return values
    }

    /// String values from the launch entry payload, nil when it is not a JSON object
    /// - parameter entry: Launch entry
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

// MARK: - System and device

private extension LaunchInfo {
    /// OS name and version, such as iOS 17.2, without a zero patch version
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

    /// Platform name
    static var platformName: String {
        #if os(macOS)
        return Constants.macOSName
        #else
        return Constants.iOSName
        #endif
    }

    /// Device model, on the simulator the model it simulates
    static func deviceModel() -> String {
        guard let model = ProcessInfo.processInfo.environment[Constants.simulatorModelKey] else {
            return LaunchInfo.machineName()
        }

        return model
    }

    /// Hardware identifier from uname, such as iPhone15,2
    static func machineName() -> String {
        var system = utsname()
        uname(&system)

        return withUnsafeBytes(of: &system.machine) { buffer in
            let bytes = buffer.prefix { byte in return byte != .zero }

            return String(decoding: bytes, as: UTF8.self)
        }
    }
}

// MARK: - Constants

private extension LaunchInfo {
    enum Constants {
        /// Key of the OS version in the launch values
        static let osKey = "os"

        /// Key of the device model in the launch values
        static let deviceKey = "device"

        /// Info.plist key of the app version
        static let shortVersionKey = "CFBundleShortVersionString"

        /// Info.plist key of the app build
        static let bundleVersionKey = "CFBundleVersion"

        /// Simulator environment variable with the device model
        static let simulatorModelKey = "SIMULATOR_MODEL_IDENTIFIER"

        /// macOS name
        static let macOSName = "macOS"

        /// iOS name
        static let iOSName = "iOS"

        /// Separator between the OS name and version
        static let nameSeparator = " "

        /// Separator between version numbers
        static let versionSeparator = "."
    }
}
