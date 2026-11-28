#if os(iOS)
import MothCore
import SwiftUI
import UIKit

extension MothTheme {
    /// Цвета темы, светлый и тёмный вариант задаёт сам цвет
    public struct Colors: Sendable, Equatable {
        /// Цвет заливки активных элементов: выбранной капсулы, плашки новых записей, переключателей
        public var accent: Color

        /// Фон экрана, в системной теме – systemGroupedBackground
        public var background: Color

        /// Фон карточек и строк, в системной теме – secondarySystemGroupedBackground
        public var surface: Color

        /// Цвет разделителей
        public var separator: Color

        /// Цвет основного текста
        public var primaryText: Color

        /// Цвет вторичного текста
        public var secondaryText: Color

        /// Фон блоков с кодом на карточке, в системной теме – tertiarySystemGroupedBackground
        public var codeBackground: Color

        /// Цвет текста в блоках с кодом
        public var codeText: Color

        /// Цвет успешного результата, например кода ответа 2xx
        public var success: Color

        /// Цвета уровней
        public var levels: LevelColors

        /// Цвет текста и значков на заливке акцентом
        public var onAccent: Color

        /// Цвета категорий, у категории не из словаря цвет считается по её оттенку
        public var categories: [LogCategory: Color]

        /// Системные динамические цвета: сгруппированные фоны экрана и карточек
        public static let system = Colors(
            accent: Color.accentColor,
            background: Color(UIColor.systemGroupedBackground),
            surface: Color(UIColor.secondarySystemGroupedBackground),
            separator: Color(UIColor.separator),
            primaryText: Color(UIColor.label),
            secondaryText: Color(UIColor.secondaryLabel),
            codeBackground: Color(UIColor.tertiarySystemGroupedBackground),
            codeText: Color(UIColor.label),
            success: Color(UIColor.systemGreen),
            levels: LevelColors.system,
            onAccent: Color.white,
            categories: [
                LogCategory.general: Color(UIColor.systemGray),
                LogCategory.network: Color(UIColor.systemBlue),
                LogCategory.analytics: Color(UIColor.systemGreen),
                LogCategory.navigation: Color(UIColor.systemTeal),
                LogCategory.push: Color(UIColor.systemPink),
                LogCategory.deeplink: Color(UIColor.systemIndigo),
                LogCategory.lifecycle: Color(UIColor.systemBrown)
            ]
        )

        /// Возвращает цвет категории: из словаря, иначе по оттенку категории, как в HTML-выгрузке
        func color(for category: LogCategory) -> Color {
            guard let color = self.categories[category] else {
                return Color(
                    hue: category.hue / Constants.hueDegrees,
                    saturation: Constants.hueSaturation,
                    brightness: Constants.hueBrightness
                )
            }

            return color
        }
    }
}

// MARK: - Константы

private extension MothTheme.Colors {
    enum Constants {
        /// Полный круг оттенков в градусах
        static let hueDegrees = 360.0

        /// Насыщенность цвета по оттенку, hsl(h, 62%, 56%) из HTML-выгрузки в HSB
        static let hueSaturation = 0.655

        /// Яркость цвета по оттенку, hsl(h, 62%, 56%) из HTML-выгрузки в HSB
        static let hueBrightness = 0.833
    }
}

extension MothTheme.Colors {
    /// Цвета уровней записей
    public struct LevelColors: Sendable, Equatable {
        /// Цвет уровня debug
        public var debug: Color

        /// Цвет уровня info
        public var info: Color

        /// Цвет уровня warning
        public var warning: Color

        /// Цвет уровня error
        public var error: Color

        /// Системные цвета уровней, debug и info серые, как вторичный текст
        public static let system = LevelColors(
            debug: Color(UIColor.secondaryLabel),
            info: Color(UIColor.secondaryLabel),
            warning: Color(UIColor.systemOrange),
            error: Color(UIColor.systemRed)
        )

        /// Возвращает цвет заданного уровня
        func color(for level: LogLevel) -> Color {
            switch level {
            case .debug:
                return self.debug

            case .info:
                return self.info

            case .warning:
                return self.warning

            case .error:
                return self.error
            }
        }
    }
}
#endif
