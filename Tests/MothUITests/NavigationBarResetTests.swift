#if os(iOS)
import Testing
import UIKit
@testable import MothUI

/// Тесты сброса оформления навбара просмотрщика
@MainActor
struct NavigationBarResetTests {
    /// Оформление приложения на навбаре заменяется системным
    @Test("навбар покрашен приложением → фон, заголовок и непрозрачность сброшены")
    func appStylingIsReplacedWithSystemDefaults() {
        let bar = UINavigationBar()
        let painted = UINavigationBarAppearance()
        painted.configureWithOpaqueBackground()
        painted.backgroundColor = UIColor.yellow
        bar.standardAppearance = painted
        bar.scrollEdgeAppearance = painted
        bar.barTintColor = UIColor.yellow
        bar.titleTextAttributes = [NSAttributedString.Key.foregroundColor: UIColor.red]
        bar.isTranslucent = false

        NavigationBarReset.apply(to: bar)

        #expect(bar.standardAppearance.backgroundColor != UIColor.yellow)
        #expect(bar.scrollEdgeAppearance?.backgroundColor != UIColor.yellow)
        #expect(bar.barTintColor == nil)
        #expect(bar.titleTextAttributes?.isEmpty ?? true)
        #expect(bar.isTranslucent)
    }

    /// Цвет кнопок остаётся цветом приложения
    @Test("у навбара цвет кнопок приложения → цвет кнопок сохранён")
    func appTintIsKept() {
        let bar = UINavigationBar()
        bar.tintColor = UIColor.purple

        NavigationBarReset.apply(to: bar)

        #expect(bar.tintColor == UIColor.purple)
    }
}
#endif
