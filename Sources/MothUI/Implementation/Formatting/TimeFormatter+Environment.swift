#if os(iOS)
import SwiftUI

/// Ключ окружения с часовым поясом времени записей
private struct TimeZoneKey: EnvironmentKey {
    /// Часовой пояс по умолчанию, устройства
    static let defaultValue = TimeZone.current
}

extension EnvironmentValues {
    /// Часовой пояс, в котором экраны MothUI показывают время записей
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
