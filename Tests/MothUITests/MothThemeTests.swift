#if os(iOS)
import MothCore
import SwiftUI
import Testing
import UIKit
@testable import MothUI

/// MothUI theme tests
struct MothThemeTests {
    /// Theme with one color set keeps the rest system
    @Test("Only accent set → other colors equal the system ones")
    func partialThemeFallsBackToSystem() {
        var colors = MothTheme.Colors.system
        colors.accent = Color.red
        let theme = MothTheme(colors: colors)

        #expect(theme.colors.accent == Color.red)
        #expect(theme.colors.background == MothTheme.Colors.system.background)
        #expect(theme.colors.surface == MothTheme.Colors.system.surface)
        #expect(theme.colors.separator == MothTheme.Colors.system.separator)
        #expect(theme.colors.primaryText == MothTheme.Colors.system.primaryText)
        #expect(theme.colors.secondaryText == MothTheme.Colors.system.secondaryText)
        #expect(theme.colors.codeBackground == MothTheme.Colors.system.codeBackground)
        #expect(theme.colors.codeText == MothTheme.Colors.system.codeText)
        #expect(theme.colors.levels == MothTheme.Colors.system.levels)
        #expect(theme.colors.onAccent == MothTheme.Colors.system.onAccent)
        #expect(theme.colors.categories == MothTheme.Colors.system.categories)
    }

    /// System theme uses system green for success
    @Test("System theme → success equals systemGreen")
    func successColorDefaultsToSystemGreen() {
        #expect(MothTheme.Colors.system.success == Color(UIColor.systemGreen))
    }

    /// All built-in categories get their color from the theme dictionary
    @Test("Built-in category → color from the theme dictionary")
    func builtInCategoriesHaveThemeColors() {
        let colors = MothTheme.Colors.system

        for category in LogCategory.builtIn {
            #expect(colors.categories[category] != nil)
        }
        #expect(colors.color(for: LogCategory.network) == Color(UIColor.systemBlue))
    }

    /// Custom category without a dictionary color is colored by hue, as in the HTML export
    @Test("Category not in the dictionary → color from its hue")
    func customCategoryUsesHue() {
        let category = LogCategory(rawValue: "payments")
        let expected = Color(hue: category.hue / 360, saturation: 0.655, brightness: 0.833)

        #expect(MothTheme.Colors.system.color(for: category) == expected)
    }

    /// Theme dictionary color overrides the hue color
    @Test("Category set in the theme → color from the theme")
    func themeOverridesCategoryColor() {
        var colors = MothTheme.Colors.system
        colors.categories[LogCategory(rawValue: "payments")] = Color.purple

        #expect(colors.color(for: LogCategory(rawValue: "payments")) == Color.purple)
    }
}
#endif
