#if os(iOS)
import SwiftUI

/// Card with a small gray title, a copy button to its right and content
struct SectionCard<Content: View>: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Localized title
    private let title: String

    /// Text for the Copy button in the title row, nil means no button
    private let copyText: (() -> String)?

    /// Card content
    private let content: Content

    /// Creates a card with a title, content and a copy button when text is given
    init(
        title: String,
        copyText: (() -> String)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.copyText = copyText
        self.content = content()
    }

    /// Card content
    var body: some View {
        return VStack(alignment: HorizontalAlignment.leading, spacing: CGFloat.zero) {
            HStack(alignment: VerticalAlignment.firstTextBaseline) {
                Text(verbatim: self.title)
                    .font(self.theme.fonts.caption.weight(Font.Weight.semibold))
                    .foregroundColor(self.theme.colors.secondaryText)

                if let copyText = self.copyText {
                    Spacer()

                    CopyButton(text: copyText)
                }
            }
            .padding(Constants.titlePadding)

            self.content
                .padding(.horizontal, Constants.horizontalPadding)
                .padding(.bottom, Constants.bottomPadding)
        }
        .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
        .background(self.theme.colors.surface)
        .clipShape(
            RoundedRectangle(
                cornerRadius: Constants.cornerRadius,
                style: RoundedCornerStyle.continuous
            )
        )
    }
}

// MARK: - Constants

private extension SectionCard {
    enum Constants {
        /// Card title insets
        static var titlePadding: EdgeInsets {
            return EdgeInsets(top: 12, leading: 15, bottom: 4, trailing: 15)
        }

        /// Horizontal content padding
        static var horizontalPadding: CGFloat { return 15 }

        /// Bottom content padding
        static var bottomPadding: CGFloat { return 12 }

        /// Corner radius
        static var cornerRadius: CGFloat { return 18 }
    }
}

// MARK: - Previews

#if DEBUG
struct SectionCard_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            SectionCard(title: "Headers") {
                SectionRows(
                    items: [["Authorization", "***et"], ["Accept", "application/json"]]
                ) { pair in
                    KeyValueRow(key: pair[0], value: pair[1])
                }
            }
            .padding()
            .background(MothTheme.Colors.system.background)
            .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
