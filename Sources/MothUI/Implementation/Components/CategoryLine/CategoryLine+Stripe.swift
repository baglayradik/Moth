#if os(iOS)
import SwiftUI

extension View {
    /// Category color stripe along the card's left edge, applied before rounding
    func mothCategoryStripe(_ color: Color) -> some View {
        return self.overlay(alignment: Alignment.leading) {
            Rectangle()
                .fill(color)
                .frame(width: CategoryLine.stripeWidth)
        }
    }
}

extension CategoryLine {
    /// Category stripe width, cards widen their left padding by it
    nonisolated static let stripeWidth: CGFloat = 4
}
#endif
