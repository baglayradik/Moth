#if os(iOS)
import MothCore
import SwiftUI
import UIKit

/// Presents the journal viewer in UIKit, the close button dismisses the controller
public final class MothViewController: UIHostingController<MothView> {
    /// Action to run after dismissal, nil if already called or not provided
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

    /// Creates the controller with the given Done action, a seam for tests
    init(
        store: any LogStore,
        theme: MothTheme,
        dismiss: @escaping (UIViewController) -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        self.onDismiss = onDismiss
        super.init(rootView: MothView(store: store, theme: theme))
        // The closure captures self, unavailable before super.init, so the root is set after it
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

    /// Creating from a storyboard is not supported
    @available(*, unavailable)
    required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Reports dismissal by both the Done button and a sheet swipe, including from navigation
    override public func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)

        if self.isBeingDismissed || self.navigationController?.isBeingDismissed == true {
            self.notifyDismissed()
        }
    }

    /// Calls the dismissal action at most once
    func notifyDismissed() {
        let onDismiss = self.onDismiss
        self.onDismiss = nil
        onDismiss?()
    }
}
#endif
