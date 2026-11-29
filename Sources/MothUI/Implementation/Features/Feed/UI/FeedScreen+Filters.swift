#if os(iOS)
import MothCore
import SwiftUI

// MARK: - Капсулы фильтров

extension FeedScreen {
    /// Ряд капсул: уровень, категория, время и медленные
    var filterBar: some View {
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Constants.chipSpacing) {
                self.sheetChip(FilterSheet.Kind.level)
                self.sheetChip(FilterSheet.Kind.category)

                FilterChip(
                    title: Strings.text(Constants.timeKey),
                    isSelected: self.model.range != nil,
                    showsChevron: true,
                    action: { self.activeSheet = Sheet.time }
                )

                FilterChip(
                    title: Strings.text(Constants.slowKey),
                    isSelected: self.model.isSlowOnly,
                    action: { self.model.isSlowOnly.toggle() }
                )
            }
            .padding(.horizontal, Constants.barInset)
            .padding(.top, Constants.barTopPadding)
            .padding(.bottom, Constants.barBottomPadding)
        }
        .mothUnclippedGlassShadows()
    }
}

// MARK: - Капсулы уровня и категории

private extension FeedScreen {
    /// Капсула уровня или категории, нажатие открывает шторку выбора
    func sheetChip(_ kind: FilterSheet.Kind) -> some View {
        let isLevel = kind == FilterSheet.Kind.level

        return FilterChip(
            title: isLevel
                ? FeedText.levelChip(self.model.levels)
                : FeedText.categoryChip(self.model.categories, choices: self.model.categoryChoices),
            isSelected: isLevel
                ? self.model.levels.isEmpty == false
                : self.model.categories.isEmpty == false,
            showsChevron: true,
            action: { self.activeSheet = Sheet.filter(kind) }
        )
    }
}

// MARK: - Тени капсул

private extension View {
    /// Не обрезает тени стекла на iOS 26, иначе обрезка по краю прокрутки рисует серую полосу
    @ViewBuilder
    func mothUnclippedGlassShadows() -> some View {
        // Без SDK iOS 26 стекла нет, капсулы на материале обрезку не замечают
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            self.scrollClipDisabled()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

// MARK: - Константы

private extension FeedScreen {
    enum Constants {
        /// Ключ капсулы времени
        static let timeKey = "feed.time"

        /// Ключ капсулы медленных запросов
        static let slowKey = "feed.slow"

        /// Расстояние между капсулами
        static let chipSpacing: CGFloat = 8

        /// Поля ряда капсул по краям
        static let barInset: CGFloat = 16

        /// Отступ ряда капсул сверху
        static let barTopPadding: CGFloat = 8

        /// Отступ ряда капсул снизу, вместе с расстоянием карточек – 12
        static let barBottomPadding: CGFloat = 6
    }
}
#endif
