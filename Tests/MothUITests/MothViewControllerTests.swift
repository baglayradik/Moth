#if os(iOS)
import MothCore
import Testing
import UIKit
@testable import MothUI

/// Тесты точек входа MothView и MothViewController
@MainActor
struct MothViewControllerTests {
    /// Замыкание «Готово» запускает закрытие показанного контроллера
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

    /// Без onDismiss у вью нет замыкания закрытия
    @Test("onDismiss не передан → у вью нет замыкания закрытия")
    func viewWithoutDismissBuilds() {
        let moth = Fixtures.makeMoth(suite: Fixtures.Constants.suitePrefix + UUID().uuidString)
        let view = MothView(store: moth, theme: MothTheme.system)

        #expect(view.onDismiss == nil)
    }
}
#endif
