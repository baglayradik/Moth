#if os(iOS)
import MothCore
import Testing
import UIKit
@testable import MothUI

/// MothView and MothViewController entry point tests
@MainActor
struct MothViewControllerTests {
    /// "Done" closure dismisses the presented controller
    @Test("замыкание «Готово» вызвано → контроллер закрывается")
    func viewControllerHostsFeedAndDismisses() {
        let moth = Fixtures.makeMoth(suite: Fixtures.Constants.suitePrefix + UUID().uuidString)
        let root = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = root
        window.makeKeyAndVisible()

        var dismissed: [UIViewController] = []
        let controller = MothViewController(
            store: moth,
            theme: MothTheme.system,
            dismiss: { dismissed.append($0) }
        )
        root.present(controller, animated: false)
        controller.loadViewIfNeeded()

        #expect(root.presentedViewController === controller)
        #expect(controller.presentingViewController === root)
        #expect(controller.rootView.onDismiss != nil)

        controller.rootView.onDismiss?()

        #expect(dismissed == [controller])

        withExtendedLifetime(window) {}
    }

    /// Without onDismiss the view has no dismiss closure
    @Test("onDismiss не передан → у вью нет замыкания закрытия")
    func viewWithoutDismissBuilds() {
        let moth = Fixtures.makeMoth(suite: Fixtures.Constants.suitePrefix + UUID().uuidString)
        let view = MothView(store: moth, theme: MothTheme.system)

        #expect(view.onDismiss == nil)
    }

    /// Repeated dismiss mark does not call the closure a second time
    @Test("закрытие отмечено дважды → onDismiss вызван один раз")
    func onDismissRunsOnce() {
        let moth = Fixtures.makeMoth(suite: Fixtures.Constants.suitePrefix + UUID().uuidString)
        var count = 0
        let controller = MothViewController(moth: moth, onDismiss: { count += 1 })

        controller.notifyDismissed()
        controller.notifyDismissed()

        #expect(count == 1)
    }

    /// Without onDismiss the dismiss mark does nothing
    @Test("onDismiss не передан, закрытие отмечено → без падения")
    func notifyWithoutOnDismissDoesNothing() {
        let moth = Fixtures.makeMoth(suite: Fixtures.Constants.suitePrefix + UUID().uuidString)
        let controller = MothViewController(moth: moth)

        controller.notifyDismissed()
    }
}
#endif
