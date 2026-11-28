#if os(iOS)
import SwiftUI

/// Строки карточки с тонким разделителем только между ними
struct SectionRows<Item, Row: View>: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Элементы строк по порядку
    let items: [Item]

    /// Вид строки по элементу
    @ViewBuilder let row: (Item) -> Row

    /// Строки с разделителями
    var body: some View {
        return VStack(alignment: HorizontalAlignment.leading, spacing: CGFloat.zero) {
            ForEach(Array(self.items.enumerated()), id: \.offset) { index, item in
                if index > Int.zero {
                    Rectangle()
                        .fill(self.theme.colors.separator)
                        .frame(height: Constants.separatorHeight)
                        // Разделитель доходит до правого края карточки, как в макете
                        .padding(.trailing, -Constants.trailingOverhang)
                }

                self.row(item)
            }
        }
        // Нижний отступ последней строки заменяет отступ карточки, чтобы зазоры не складывались
        .padding(.bottom, -Constants.cardBottomPadding)
    }
}

// MARK: - Константы

private extension SectionRows {
    enum Constants {
        /// Толщина разделителя строк
        static var separatorHeight: CGFloat { return 0.5 }

        /// На сколько разделитель выходит за содержимое справа, равно отступу карточки
        static var trailingOverhang: CGFloat { return 15 }

        /// Нижний отступ карточки, который строки забирают себе
        static var cardBottomPadding: CGFloat { return 12 }
    }
}
#endif
