#if os(iOS)
import MothCore
import SwiftUI

/// Подзаголовок карточки
struct CategoryLine: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Категория записи
    let category: LogCategory

    /// Текст после категории
    let detail: String?

    /// Число строк текста после категории
    let lineLimit: Int?

    /// Категория и текст после неё в одну строку по базовой линии
    var body: some View {
        return HStack(alignment: VerticalAlignment.firstTextBaseline, spacing: 0) {
            Text(verbatim: self.category.rawValue)
                .fontWeight(Font.Weight.semibold)
                .foregroundColor(self.theme.colors.color(for: self.category))
                .lineLimit(Constants.categoryLineLimit)
                .layoutPriority(1)

            if let detail = self.detail {
                Text(verbatim: Constants.separator + detail)
                    .foregroundColor(self.theme.colors.secondaryText)
                    .lineLimit(self.lineLimit)
                    .truncationMode(Text.TruncationMode.tail)
                    .fixedSize(horizontal: false, vertical: self.lineLimit == nil)
            }
        }
    }
}

// MARK: - Константы

private extension CategoryLine {
    enum Constants {
        /// Категория всегда в одну строку
        static let categoryLineLimit = 1

        /// Разделитель категории и текста после неё
        static let separator = " · "
    }
}
#endif
