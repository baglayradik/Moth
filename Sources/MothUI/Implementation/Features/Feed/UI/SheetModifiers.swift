#if os(iOS)
import SwiftUI

// MARK: - Высота шторки по содержимому

extension View {
    /// Сообщает высоту вью наверх, высоты нескольких вью складываются
    func mothReportHeight() -> some View {
        return self.background(
            GeometryReader { proxy in
                return Color.clear.preference(key: HeightKey.self, value: proxy.size.height)
            }
        )
    }

    /// Вызывает действие с суммой высот, сообщённых вью внутри
    func mothOnHeightChange(_ action: @escaping (CGFloat) -> Void) -> some View {
        return self.onPreferenceChange(HeightKey.self) { height in
            action(height)
        }
    }

    /// Шторка высотой по содержимому плюс отступы, не выше заданной, на iOS 15 – во весь экран
    func mothFittedDetent(extra: CGFloat, maxHeight: CGFloat) -> some View {
        return self.modifier(FittedDetent(extra: extra, maxHeight: maxHeight))
    }
}

/// Сумма высот вью, которые сообщили свою высоту
private struct HeightKey: PreferenceKey {
    /// Ни одна вью высоту не сообщила
    static let defaultValue: CGFloat = .zero

    /// Складывает высоты соседних вью
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value += nextValue()
    }
}

/// Высота шторки по сумме высот содержимого с ручкой, до первого замера – средняя
private struct FittedDetent: ViewModifier {
    /// Отступы и промежутки, которых нет в сообщённых высотах
    let extra: CGFloat

    /// Наибольшая высота шторки, выше неё содержимое прокручивается
    let maxHeight: CGFloat

    /// Сумма сообщённых высот содержимого
    @State private var contentHeight: CGFloat = .zero

    /// Шторка с высотой по содержимому на iOS 16 и новее
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16, *) {
            content
                .mothOnHeightChange { height in
                    self.contentHeight = height
                }
                .presentationDetents([self.detent])
                .presentationDragIndicator(Visibility.visible)
        } else {
            content
        }
    }

    /// Высота по содержимому, пока замера или предела нет – средняя
    @available(iOS 16, *)
    var detent: PresentationDetent {
        guard self.contentHeight > .zero, self.maxHeight > .zero else {
            return PresentationDetent.medium
        }

        return PresentationDetent.height(min(self.contentHeight + self.extra, self.maxHeight))
    }
}

// MARK: - Фон шторки

extension View {
    /// Фон темы до iOS 26, чтобы карточка полосы не сливалась, на iOS 26 – системное стекло
    @ViewBuilder
    func mothSheetBackground(_ color: Color) -> some View {
        // Системное стекло шторки появляется только при сборке с SDK iOS 26
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            self
        } else {
            self.background(color.ignoresSafeArea())
        }
        #else
        self.background(color.ignoresSafeArea())
        #endif
    }
}
#endif
