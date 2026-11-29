#if os(iOS)
import MothCore
import SwiftUI
import UIKit

/// Presents the journal viewer in UIKit, the close button dismisses the controller
public final class MothViewController: UIHostingController<MothView> {
    /// Creates the journal controller for the given logger
    public convenience init(moth: Moth, theme: MothTheme = MothTheme.system) {
        self.init(store: moth, theme: theme, dismiss: { controller in
            controller.dismiss(animated: true)
        })
    }

    /// Создаёт контроллер с заданным действием «Готово», шов для тестов
    init(store: any LogStore, theme: MothTheme, dismiss: @escaping (UIViewController) -> Void) {
        super.init(rootView: MothView(store: store, theme: theme))
        // Замыкание нужно self, которого нет до super.init, поэтому корень заменяется после него
        self.rootView = MothView(
            store: store,
            theme: theme,
            onDismiss: { [weak self] in
                if let self = self {
                    dismiss(self)
                }
            }
        )
    }

    /// Создание из storyboard не поддерживается
    @available(*, unavailable)
    required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
#endif
