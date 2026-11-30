#if os(iOS)
import SwiftUI

/// Environment key with the time zone of entry times
private struct TimeZoneKey: EnvironmentKey {
    /// Default time zone, the device's one
    static let defaultValue = TimeZone.current
}

extension EnvironmentValues {
    /// Time zone in which MothUI screens show entry times
    var mothTimeZone: TimeZone {
        get {
            return self[TimeZoneKey.self]
        }
        set {
            self[TimeZoneKey.self] = newValue
        }
    }
}
#endif
