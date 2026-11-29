#if os(iOS)
import MothCore
import SwiftUI

// MARK: - Строки уровней

/// Строки шторки «Уровень»: бейджи уровней от простых к серьёзным с долей записей
struct LevelRows: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Модель ленты, из её сводки берутся счётчики
    @ObservedObject var model: FeedModel

    /// Уровни, выбранные в шторке, пустой набор – все уровни
    @Binding var selection: Set<LogLevel>

    /// Подпись и карточка строк
    var body: some View {
        let levels = LogLevel.allCases
        let counts = levels.map { level in return self.model.count(of: level) }

        return FilterList(counts: counts) { index in
            let level = levels[index]

            FilterRow(
                label: LevelFormatter(level: level).title,
                count: counts[index],
                maxCount: counts.maxCount,
                color: self.theme.colors.levels.color(for: level),
                isSelected: self.selection.contains(level),
                action: { self.selection.formSymmetricDifference([level]) }
            ) {
                Badge(
                    LevelFormatter(level: level).title,
                    color: self.theme.colors.levels.color(for: level)
                )
            }
        }
    }
}

// MARK: - Строки категорий

/// Строки шторки «Категория»: названия в цвете категории с долей записей
struct CategoryRows: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Модель ленты, из её сводки берутся категории и счётчики
    @ObservedObject var model: FeedModel

    /// Категории, выбранные в шторке, пустой набор – все категории
    @Binding var selection: Set<LogCategory>

    /// Подпись и карточка строк
    var body: some View {
        let categories = self.model.categoryChoices
        let counts = categories.map { category in return self.model.count(of: category) }

        return FilterList(counts: counts) { index in
            let category = categories[index]
            let color = self.theme.colors.color(for: category)

            FilterRow(
                label: category.rawValue,
                count: counts[index],
                maxCount: counts.maxCount,
                color: color,
                isSelected: self.selection.contains(category),
                action: { self.selection.formSymmetricDifference([category]) }
            ) {
                Text(verbatim: category.rawValue)
                    .font(self.theme.fonts.body.weight(Font.Weight.semibold))
                    .foregroundColor(color)
            }
        }
    }
}

// MARK: - Наибольший счётчик

private extension Array where Element == Int? {
    /// Наибольший счётчик строк, без сводки – nil
    var maxCount: Int? {
        return self.compactMap { count in return count }.max()
    }
}
#endif
