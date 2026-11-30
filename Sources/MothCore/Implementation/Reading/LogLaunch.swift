import Foundation

/// App launch that has a record in the journal
package struct LogLaunch: Identifiable, Hashable, Sendable {
    /// Launch identifier
    package let id: UUID

    /// Time of the launch record
    package let date: Date

    /// Launch details: app version and build, OS, device and app values
    package let info: [String: String]

    /// App version
    package var appVersion: String? {
        return self.info[LaunchInfo.appVersionKey]
    }

    /// App build number
    package var build: String? {
        return self.info[LaunchInfo.buildKey]
    }
}
