#if os(iOS)
import SwiftUI

/// Стеклянный сегмент выбора
struct GlassSegment<Item: Hashable>: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Варианты по порядку
    let items: [Item]

    /// Выбранный вариант
    @Binding var selection: Item

    /// Название варианта
    let title: (Item) -> String

    /// Содержимое сегмента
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

// MARK: - Помощники

private extension GlassSegment {
    /// Кнопка варианта, у выбранного полужирный текст на подложке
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

// MARK: - Константы

private extension GlassSegment {
    enum Constants {
        /// Отступ вариантов от края стекла
        static var padding: CGFloat { return 3 }

        /// Высота варианта, вместе с отступами сегмент 38
        static var segmentHeight: CGFloat { return 32 }

        /// Число строк названия
        static var lineLimit: Int { return 1 }

        /// Прозрачность тени выбранного варианта
        static var shadowOpacity: Double { return 0.1 }

        /// Радиус тени выбранного варианта
        static var shadowRadius: CGFloat { return 4 }

        /// Смещение тени вниз
        static var shadowOffset: CGFloat { return 2 }

        /// Толщина обводки выбранного варианта, отделяет его от стекла в тёмной теме
        static var strokeWidth: CGFloat { return 0.5 }
    }
}
#endif
