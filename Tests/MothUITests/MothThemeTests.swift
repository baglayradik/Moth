#if os(iOS)
import MothCore
import SwiftUI
import Testing
import UIKit
@testable import MothUI

/// Тесты темы MothUI
struct MothThemeTests {
    /// Тема с одним заданным цветом оставляет остальные системными
    @Test("Задан только accent → остальные цвета равны системным")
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

    /// Системная тема использует системный зелёный для успеха
    @Test("Системная тема → success равен systemGreen")
    func successColorDefaultsToSystemGreen() {
        #expect(MothTheme.Colors.system.success == Color(UIColor.systemGreen))
    }

    /// Все встроенные категории получают свой цвет из словаря темы
    @Test("Встроенная категория → цвет из словаря темы")
    func builtInCategoriesHaveThemeColors() {
        let colors = MothTheme.Colors.system

        for category in LogCategory.builtIn {
            #expect(colors.categories[category] != nil)
        }
        #expect(colors.color(for: LogCategory.network) == Color(UIColor.systemBlue))
    }

    /// Своя категория без цвета в словаре красится по оттенку, как в HTML-выгрузке
    @Test("Категория не из словаря → цвет по её оттенку")
    func customCategoryUsesHue() {
        let category = LogCategory(rawValue: "payments")
        let expected = Color(hue: category.hue / 360, saturation: 0.655, brightness: 0.833)

        #expect(MothTheme.Colors.system.color(for: category) == expected)
    }

    /// Цвет из словаря темы перекрывает цвет по оттенку
    @Test("Категория задана в теме → цвет из темы")
    func themeOverridesCategoryColor() {
        var colors = MothTheme.Colors.system
        colors.categories[LogCategory(rawValue: "payments")] = Color.purple

        #expect(colors.color(for: LogCategory(rawValue: "payments")) == Color.purple)
    }
}
#endif
