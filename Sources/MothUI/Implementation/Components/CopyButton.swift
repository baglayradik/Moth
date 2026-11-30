#if os(iOS)
import SwiftUI
import UIKit

/// Copy button that briefly shows "Copied"
struct CopyButton: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Whether the copy feedback is shown
    @State private var isCopied = false

    /// Text to copy, built only on tap
    private let text: () -> String

    /// Creates the button, the text to copy is built on tap
    init(text: @escaping () -> String) {
        self.text = text
    }

    /// Button label
    var body: some View {
        return Button(action: self.copy) {
            Text(verbatim: Strings.text(self.isCopied ? Constants.copiedKey : Constants.copyKey))
                .font(self.theme.fonts.caption)
        }
    }
}

// MARK: - Helpers

private extension CopyButton {
    /// Copies the text to the pasteboard and briefly shows the feedback
    func copy() {
        UIPasteboard.general.string = self.text()
        self.isCopied = true

        DispatchQueue.main.asyncAfter(deadline: DispatchTime.now() + Constants.feedbackDuration) {
            self.isCopied = false
        }
    }
}

// MARK: - Constants

private extension CopyButton {
    enum Constants {
        /// Key of the copy button label
        static let copyKey = "codeBlock.copy"

        /// Key of the copy feedback label
        static let copiedKey = "codeBlock.copied"

        /// How many seconds the feedback is shown
        static let feedbackDuration = 1.5
    }
}
#endif
