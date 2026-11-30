#if os(iOS)
import SwiftUI

/// Filter capsule
struct FilterChip: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Localized title
    private let title: String

    /// Whether the chip is selected
    private let isSelected: Bool

    /// Whether a chevron is shown after the title
    private let showsChevron: Bool

    /// Tap action
    private let action: () -> Void

    /// Creates a filter capsule
    init(
        title: String,
        isSelected: Bool,
        showsChevron: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isSelected = isSelected
        self.showsChevron = showsChevron
        self.action = action
    }

    /// Capsule content
    var body: some View {
        return Button(action: self.action) {
            self.capsule
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityAddTraits(self.isSelected ? AccessibilityTraits.isSelected : [])
    }
}

// MARK: - Capsule

private extension FilterChip {
    /// Title with a chevron on the capsule background
    @ViewBuilder
    var capsule: some View {
        let colors = self.theme.colors
        let content = HStack(spacing: Constants.spacing) {
            Text(self.title)

            if self.showsChevron {
                Image(systemName: Constants.chevronName)
                    .font(self.theme.fonts.caption.weight(Font.Weight.bold))
            }
        }
        .font(self.theme.fonts.subheadline.weight(Font.Weight.medium))
        .foregroundColor(self.isSelected ? colors.onAccent : colors.secondaryText)
        .padding(.horizontal, Constants.horizontalPadding)
        .frame(minHeight: Constants.height)

        if self.isSelected {
            content.background(colors.accent, in: Capsule())
        } else {
            content.mothGlass(in: Capsule())
        }
    }
}

// MARK: - Constants

private extension FilterChip {
    enum Constants {
        /// Chevron symbol name
        static let chevronName = "chevron.down"

        /// Spacing between the title and the chevron
        static let spacing = 5.0

        /// Horizontal padding
        static let horizontalPadding = 13.0

        /// Capsule height
        static let height = 32.0
    }
}

// MARK: - Previews

#if DEBUG
struct FilterChip_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            HStack {
                FilterChip(title: "Ошибки", isSelected: true, action: {})
                FilterChip(
                    title: "Категория",
                    isSelected: false,
                    showsChevron: true,
                    action: {}
                )
            }
            .padding()
            .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
