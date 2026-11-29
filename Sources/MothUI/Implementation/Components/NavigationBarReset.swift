#if os(iOS)
import SwiftUI
import UIKit

/// Возвращает навбару просмотрщика системный вид: глобальный UIAppearance приложения его не красит
struct NavigationBarReset: UIViewControllerRepresentable {
    /// Контроллер-метка, через который виден навигационный контроллер просмотрщика
    func makeUIViewController(context: Context) -> Controller {
        return Controller()
    }

    /// Обновлять нечего, навбар сбрасывается при появлении
    func updateUIViewController(_ controller: Controller, context: Context) { }

    /// Сбрасывает фон, заголовок и прозрачность навбара, цвет кнопок остаётся цветом приложения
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

// MARK: - Контроллер

extension NavigationBarReset {
    /// Невидимый контроллер внутри стека просмотрщика
    final class Controller: UIViewController {
        /// Сбрасывает навбар, когда контроллер уже в стеке и навбар доступен
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)

            if let bar = self.navigationController?.navigationBar {
                NavigationBarReset.apply(to: bar)
            }
        }
    }
}
#endif
