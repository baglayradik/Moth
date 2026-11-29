#if os(iOS)
import SwiftUI
import UIKit

/// Системный лист «Поделиться» над UIActivityViewController
struct ShareActivityView: UIViewControllerRepresentable {
    /// Что отправляется
    let items: [Any]

    /// Создаёт системный контроллер
    func makeUIViewController(context: Context) -> UIActivityViewController {
        return UIActivityViewController(activityItems: self.items, applicationActivities: nil)
    }

    /// Контроллер не меняется после создания
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#endif
