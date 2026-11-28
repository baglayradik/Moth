#if os(iOS)
import SwiftUI

/// Тема MothUI, задаёт цвета и шрифты всех экранов и компонентов
public struct MothTheme: Sendable {
    /// Цвета темы
    public var colors: Colors

    /// Шрифты темы
    public var fonts: Fonts

    /// Создаёт тему из цветов и шрифтов
    public init(colors: Colors = Colors.system, fonts: Fonts = Fonts.system) {
        self.colors = colors
        self.fonts = fonts
    }

    /// Тема на системных динамических цветах и шрифтах
    public static let system = MothTheme()
}
#endif
