#if os(iOS)
import MothCore
import SwiftUI
import UIKit

extension MothTheme {
    /// Theme colors, each color carries its own light and dark variant
    public struct Colors: Sendable, Equatable {
        /// Accent color for selected chips, the new entries pill, toggles and the activity strip
        public var accent: Color

        /// Screen background, systemGroupedBackground in the system theme
        public var background: Color

        /// Background of cards and rows, secondarySystemGroupedBackground in the system theme
        public var surface: Color

        /// Separator color
        public var separator: Color

        /// Primary text color
        public var primaryText: Color

        /// Secondary text color
        public var secondaryText: Color

        /// Background of code blocks, tertiarySystemGroupedBackground in the system theme
        public var codeBackground: Color

        /// Text color in code blocks
        public var codeText: Color

        /// Color of a successful result, such as a 2xx response code
        public var success: Color

        /// Level colors
        public var levels: LevelColors

        /// Color of text and icons on an accent fill
        public var onAccent: Color

        /// Category colors, other categories get a color from their hue
        public var categories: [LogCategory: Color]

        /// System dynamic colors with grouped screen and card backgrounds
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

        /// Returns the category color from the dictionary, else by its hue as in the HTML export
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

// MARK: - Constants

private extension MothTheme.Colors {
    enum Constants {
        /// Full hue circle in degrees
        static let hueDegrees = 360.0

        /// Saturation of a hue color, hsl(h, 62%, 56%) from the HTML export in HSB
        static let hueSaturation = 0.655

        /// Brightness of a hue color, hsl(h, 62%, 56%) from the HTML export in HSB
        static let hueBrightness = 0.833
    }
}

extension MothTheme.Colors {
    /// Colors of entry levels
    public struct LevelColors: Sendable, Equatable {
        /// Color of the debug level
        public var debug: Color

        /// Color of the info level
        public var info: Color

        /// Color of the warning level
        public var warning: Color

        /// Color of the error level
        public var error: Color

        /// System level colors, debug and info are grey like secondary text
        public static let system = LevelColors(
            debug: Color(UIColor.secondaryLabel),
            info: Color(UIColor.secondaryLabel),
            warning: Color(UIColor.systemOrange),
            error: Color(UIColor.systemRed)
        )

        /// Returns the color of the given level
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
