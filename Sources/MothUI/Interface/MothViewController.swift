#if os(iOS)
import MothCore
import SwiftUI
import UIKit

/// Presents the journal viewer in UIKit, the close button dismisses the controller
public final class MothViewController: UIHostingController<MothView> {
    /// Действие после закрытия, nil – уже вызвано или не передано
    private var onDismiss: (() -> Void)?

    /// Creates the journal controller for the given logger, onDismiss runs once after it is closed
    public convenience init(
        moth: Moth,
        theme: MothTheme = MothTheme.system,
        onDismiss: (() -> Void)? = nil
    ) {
        self.init(
            store: moth,
            theme: theme,
            dismiss: { controller in
                controller.dismiss(animated: true)
            },
            onDismiss: onDismiss
        )
    }

    /// Создаёт контроллер с заданным действием «Готово», шов для тестов
    init(
        store: any LogStore,
        theme: MothTheme,
        dismiss: @escaping (UIViewController) -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        self.onDismiss = onDismiss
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

    /// Сообщает о закрытии и кнопкой «Готово», и свайпом листа, в том числе из навигации
    override public func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)

        if self.isBeingDismissed || self.navigationController?.isBeingDismissed == true {
            self.notifyDismissed()
        }
    }

    /// Вызывает действие после закрытия не больше одного раза
    func notifyDismissed() {
        let onDismiss = self.onDismiss
        self.onDismiss = nil
        onDismiss?()
    }
}
#endif
