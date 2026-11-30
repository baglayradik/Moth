#if os(iOS)
import MothCore
import SwiftUI

// MARK: - Level rows

/// "Level" sheet rows: level badges from least to most severe with the entry share
struct LevelRows: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Feed model whose summary provides the counters
    @ObservedObject var model: FeedModel

    /// Levels picked in the sheet, an empty set means all levels
    @Binding var selection: Set<LogLevel>

    /// Caption and row card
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

// MARK: - Category rows

/// "Category" sheet rows: names in the category color with the entry share
struct CategoryRows: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Feed model whose summary provides categories and counters
    @ObservedObject var model: FeedModel

    /// Categories picked in the sheet, an empty set means all categories
    @Binding var selection: Set<LogCategory>

    /// Caption and row card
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

// MARK: - Largest counter

private extension Array where Element == Int? {
    /// Largest row counter, nil without a summary
    var maxCount: Int? {
        return self.compactMap { count in return count }.max()
    }
}
#endif
