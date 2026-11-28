#if os(iOS)
import SwiftUI

/// Ключ окружения с темой MothUI
private struct ThemeKey: EnvironmentKey {
    /// Тема по умолчанию, системная
    static let defaultValue = MothTheme.system
}

extension EnvironmentValues {
    /// Тема MothUI, которую читают все компоненты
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
    /// Задаёт тему MothUI для вью и всех вложенных
    func mothTheme(_ theme: MothTheme) -> some View {
        return self.environment(\.mothTheme, theme)
    }
}
#endif
