import SwiftUI
import MothUI

/// Темы журнала, которые демо передаёт в MothView
enum DemoTheme {
    /// Тема с жёлтым акцентом F5C400 на остальных системных цветах и шрифтах
    static let yellow: MothTheme = {
        var colors = MothTheme.Colors.system
        colors.accent = Color(
            red: Constants.red,
            green: Constants.green,
            blue: Constants.blue
        )
        colors.onAccent = Color.black

        return MothTheme(colors: colors)
    }()
}

// MARK: - Константы

private extension DemoTheme {
    enum Constants {
        /// Красная составляющая акцента F5C400
        static let red = 245.0 / 255.0

        /// Зелёная составляющая акцента F5C400
        static let green = 196.0 / 255.0

        /// Синяя составляющая акцента F5C400
        static let blue = 0.0
    }
}
