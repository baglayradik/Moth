#if os(iOS)
import SwiftUI

/// Environment key with the MothUI theme
private struct ThemeKey: EnvironmentKey {
    /// Default theme, the system one
    static let defaultValue = MothTheme.system
}

extension EnvironmentValues {
    /// MothUI theme read by all components
    var mothTheme: MothTheme {
        get {
            return self[ThemeKey.self]
        }
        set {
            self[ThemeKey.self] = newValue
        }
    }
}

extension View {
    /// Sets the MothUI theme for the view and all nested views
    func mothTheme(_ theme: MothTheme) -> some View {
        return self.environment(\.mothTheme, theme)
    }
}
#endif
