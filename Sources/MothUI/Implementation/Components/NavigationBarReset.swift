#if os(iOS)
import SwiftUI
import UIKit

/// Restores the system look of the viewer's navigation bar, the app's UIAppearance does not apply
struct NavigationBarReset: UIViewControllerRepresentable {
    /// Marker controller that exposes the viewer's navigation controller
    func makeUIViewController(context: Context) -> Controller {
        return Controller()
    }

    /// Nothing to update, the navigation bar is reset on appearance
    func updateUIViewController(_ controller: Controller, context: Context) { }

    /// Resets the bar background, title and transparency, buttons keep the app tint color
    static func apply(to bar: UINavigationBar) {
        let standard = UINavigationBarAppearance()
        standard.configureWithDefaultBackground()
        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()

        bar.standardAppearance = standard
        bar.compactAppearance = standard
        bar.scrollEdgeAppearance = edge
        bar.compactScrollEdgeAppearance = edge
        bar.barTintColor = nil
        bar.titleTextAttributes = [:]
        bar.largeTitleTextAttributes = [:]
        bar.isTranslucent = true
    }
}

// MARK: - Controller

extension NavigationBarReset {
    /// Invisible controller inside the viewer's stack
    final class Controller: UIViewController {
        /// Resets the navigation bar once the controller is in the stack and the bar is available
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)

            if let bar = self.navigationController?.navigationBar {
                NavigationBarReset.apply(to: bar)
            }
        }
    }
}
#endif
