#if os(iOS)
import SwiftUI

extension View {
    /// Полоса цвета категории по левому краю карточки, ставится до скругления
    func mothCategoryStripe(_ color: Color) -> some View {
        return self.overlay(alignment: Alignment.leading) {
            Rectangle()
                .fill(color)
                .frame(width: CategoryLine.stripeWidth)
        }
    }
}

extension CategoryLine {
    /// Ширина полосы категории, на неё карточки увеличивают левый отступ
    nonisolated static let stripeWidth: CGFloat = 4
}
#endif
