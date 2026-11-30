#if os(iOS)
import SwiftUI
import UIKit

/// System share sheet over UIActivityViewController
struct ShareActivityView: UIViewControllerRepresentable {
    /// Items to share
    let items: [Any]

    /// Creates the system controller
    func makeUIViewController(context: Context) -> UIActivityViewController {
        return UIActivityViewController(activityItems: self.items, applicationActivities: nil)
    }

    /// The controller does not change after creation
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#endif
