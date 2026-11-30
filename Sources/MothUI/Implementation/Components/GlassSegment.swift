#if os(iOS)
import SwiftUI

/// Glass segmented picker
struct GlassSegment<Item: Hashable>: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Options in order
    let items: [Item]

    /// Selected option
    @Binding var selection: Item

    /// Option title
    let title: (Item) -> String

    /// Segment content
    var body: some View {
        return HStack(spacing: CGFloat.zero) {
            ForEach(self.items, id: \.self) { item in
                self.segment(item, isSelected: item == self.selection)
            }
        }
        .padding(Constants.padding)
        .mothGlass(in: Capsule())
    }
}

// MARK: - Helpers

private extension GlassSegment {
    /// Option button, the selected one has bold text on a background
    func segment(_ item: Item, isSelected: Bool) -> some View {
        let colors = self.theme.colors
        let weight = isSelected ? Font.Weight.semibold : Font.Weight.medium

        return Button {
            self.selection = item
        } label: {
            Text(verbatim: self.title(item))
                .font(self.theme.fonts.subheadline.weight(weight))
                .foregroundColor(isSelected ? colors.primaryText : colors.secondaryText)
                .lineLimit(Constants.lineLimit)
                .frame(maxWidth: CGFloat.infinity, minHeight: Constants.segmentHeight)
                .background(
                    Capsule()
                        .fill(isSelected ? colors.surface : Color.clear)
                        .shadow(
                            color: Color.black.opacity(
                                isSelected ? Constants.shadowOpacity : Double.zero
                            ),
                            radius: Constants.shadowRadius,
                            x: .zero,
                            y: Constants.shadowOffset
                        )
                        .overlay(
                            Capsule().stroke(
                                isSelected ? colors.separator : Color.clear,
                                lineWidth: Constants.strokeWidth
                            )
                        )
                )
                .contentShape(Capsule())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityAddTraits(isSelected ? AccessibilityTraits.isSelected : [])
    }
}

// MARK: - Constants

private extension GlassSegment {
    enum Constants {
        /// Inset of the options from the glass edge
        static var padding: CGFloat { return 3 }

        /// Option height, the segment is 38 together with the insets
        static var segmentHeight: CGFloat { return 32 }

        /// Number of title lines
        static var lineLimit: Int { return 1 }

        /// Shadow opacity of the selected option
        static var shadowOpacity: Double { return 0.1 }

        /// Shadow radius of the selected option
        static var shadowRadius: CGFloat { return 4 }

        /// Downward shadow offset
        static var shadowOffset: CGFloat { return 2 }

        /// Border width of the selected option, separates it from the glass in dark mode
        static var strokeWidth: CGFloat { return 0.5 }
    }
}
#endif
