#if os(iOS)
import Testing
import UIKit
@testable import MothUI

/// Viewer navigation bar appearance reset tests
@MainActor
struct NavigationBarResetTests {
    /// App appearance on the navigation bar is replaced with the system one
    @Test("Nav bar styled by the app → background, title and translucency reset")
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

    /// Button color stays the app color
    @Test("Nav bar has the app's button color → button color kept")
    func appTintIsKept() {
        let bar = UINavigationBar()
        bar.tintColor = UIColor.purple

        NavigationBarReset.apply(to: bar)

        #expect(bar.tintColor == UIColor.purple)
    }
}
#endif
