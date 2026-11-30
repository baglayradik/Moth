#if os(iOS)
import SwiftUI
import UIKit

/// Key-value row: small key on top, monospaced value at full width
struct KeyValueRow: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Value name
    let key: String

    /// Value, masked parts are shown with a lock
    let value: String

    /// Row content
    var body: some View {
        let fonts = self.theme.fonts

        return VStack(alignment: HorizontalAlignment.leading, spacing: Constants.keySpacing) {
            Text(verbatim: self.key)
                .font(fonts.caption)
                .foregroundColor(self.theme.colors.secondaryText)

            // Breaks anywhere so long identifiers and tokens are not hyphenated by syllables
            MaskedText(self.value, breaksAnywhere: true)
                .font(fonts.monospacedCaption)
                .foregroundColor(self.theme.colors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
        .padding(.vertical, Constants.verticalPadding)
        .contentShape(Rectangle())
        // Selection would copy the invisible line breaks, so the original value is copied
        .contextMenu {
            Button(Strings.text(Constants.copyKey)) {
                UIPasteboard.general.string = self.value
            }
        }
    }
}

// MARK: - Constants

private extension KeyValueRow {
    enum Constants {
        /// Vertical row padding
        static let verticalPadding: CGFloat = 8

        /// Spacing between the key and the value
        static let keySpacing: CGFloat = 3

        /// Key of the Copy menu item
        static let copyKey = "codeBlock.copy"
    }
}
#endif
