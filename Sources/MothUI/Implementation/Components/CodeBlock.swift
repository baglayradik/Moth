#if os(iOS)
import SwiftUI

/// Monospaced text block on a code background
struct CodeBlock: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Copyable text
    private let text: String

    /// Creates a block with the given text
    init(_ text: String) {
        self.text = text
    }

    /// Block content
    var body: some View {
        return Text(verbatim: self.text)
            .font(self.theme.fonts.monospacedCaption)
            .foregroundColor(self.theme.colors.codeText)
            .textSelection(EnabledTextSelectability.enabled)
            .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
            .padding(Constants.padding)
            .background(self.theme.colors.codeBackground)
            .cornerRadius(Constants.cornerRadius)
    }
}

// MARK: - Constants

private extension CodeBlock {
    enum Constants {
        /// Inner padding
        static let padding: CGFloat = 12

        /// Corner radius
        static let cornerRadius: CGFloat = 10
    }
}

// MARK: - Previews

#if DEBUG
struct CodeBlock_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            CodeBlock("{\n  \"status\": 200\n}")
                .padding()
                .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
