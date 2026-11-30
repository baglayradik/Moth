#if os(iOS)
import SwiftUI

/// Badge with colored text on a background of the same color
struct Badge: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Badge text
    private let text: String

    /// Text and background color, gray if none
    private let color: Color?

    /// Whether the text uses a monospaced font
    private let monospaced: Bool

    /// Creates a badge with the given text and color
    init(_ text: String, color: Color?, monospaced: Bool = false) {
        self.text = text
        self.color = color
        self.monospaced = monospaced
    }

    /// Badge content
    var body: some View {
        let tint = self.color ?? self.theme.colors.secondaryText
        let font = self.monospaced ? self.theme.fonts.monospacedCaption : self.theme.fonts.caption

        return Text(self.text)
            .font(font.weight(Font.Weight.bold))
            .foregroundColor(tint)
            .lineLimit(Constants.lineLimit)
            .padding(.horizontal, Constants.horizontalPadding)
            .frame(minHeight: Constants.minHeight)
            .background(tint.opacity(Constants.backgroundOpacity))
            .cornerRadius(Constants.cornerRadius)
    }
}

// MARK: - Constants

private extension Badge {
    enum Constants {
        /// Number of text lines
        static let lineLimit = 1

        /// Horizontal padding
        static let horizontalPadding = 7.0

        /// Minimum height
        static let minHeight = 20.0

        /// Corner radius
        static let cornerRadius = 6.0

        /// Background opacity
        static let backgroundOpacity = 0.15
    }
}

// MARK: - Previews

#if DEBUG
struct Badge_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            HStack {
                Badge("200", color: MothTheme.Colors.system.success)
                Badge("404", color: MothTheme.Colors.LevelColors.system.warning)
                Badge("GET", color: nil, monospaced: true)
                Badge("Инфо", color: nil)
            }
            .padding()
            .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
