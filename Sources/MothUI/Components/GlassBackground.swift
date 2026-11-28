#if os(iOS)
import SwiftUI

extension View {
    /// Заливает фон стеклом на iOS 26 и тонким материалом на более ранних версиях
    func mothGlass<S: Shape>(in shape: S) -> some View {
        return self.modifier(GlassModifier(shape: shape))
    }
}

/// Модификатор стекла заданной формы
private struct GlassModifier<S: Shape>: ViewModifier {
    /// Форма стеклянной подложки
    let shape: S

    /// Содержимое на стеклянной подложке
    @ViewBuilder
    func body(content: Content) -> some View {
        // Glass есть только в SDK iOS 26, старый Xcode собирает одну подложку из материала
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            content.glassEffect(Glass.regular, in: self.shape)
        } else {
            content.background(.ultraThinMaterial, in: self.shape)
        }
        #else
        content.background(.ultraThinMaterial, in: self.shape)
        #endif
    }
}
#endif
