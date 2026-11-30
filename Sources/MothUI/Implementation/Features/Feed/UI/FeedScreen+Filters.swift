#if os(iOS)
import MothCore
import SwiftUI

// MARK: - Filter chips

extension FeedScreen {
    /// Chip row: level, category, time and slow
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

// MARK: - Level and category chips

private extension FeedScreen {
    /// Level or category chip, tapping opens the picker sheet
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

// MARK: - Chip shadows

private extension View {
    /// Keeps glass shadows unclipped on iOS 26, where clipping at the scroll edge draws a gray band
    @ViewBuilder
    func mothUnclippedGlassShadows() -> some View {
        // Without the iOS 26 SDK there's no glass, and material chips don't notice clipping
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

// MARK: - Constants

private extension FeedScreen {
    enum Constants {
        /// Time chip key
        static let timeKey = "feed.time"

        /// Slow requests chip key
        static let slowKey = "feed.slow"

        /// Spacing between chips
        static let chipSpacing: CGFloat = 8

        /// Chip row side margins
        static let barInset: CGFloat = 16

        /// Chip row top padding
        static let barTopPadding: CGFloat = 8

        /// Chip row bottom padding, 12 together with card spacing
        static let barBottomPadding: CGFloat = 6
    }
}
#endif
