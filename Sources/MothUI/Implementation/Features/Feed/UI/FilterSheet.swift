#if os(iOS)
import MothCore
import SwiftUI

/// "Level" or "Category" sheet
struct FilterSheet: View {
    /// Filter picked in the sheet
    enum Kind {
        /// Entry levels
        case level

        /// Entry categories
        case category
    }

    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Sheet dismissal
    @Environment(\.dismiss) private var dismiss

    /// Feed model whose filters change only on "Done"
    @ObservedObject private var model: FeedModel

    /// Sheet filter
    private let kind: Kind

    /// Levels picked in the sheet before "Done", an empty set means all levels
    @State private var draftLevels: Set<LogLevel>

    /// Categories picked in the sheet before "Done", an empty set means all categories
    @State private var draftCategories: Set<LogCategory>

    /// Maximum sheet height, the list scrolls beyond it
    private let maxHeight: CGFloat

    /// Creates the sheet with the feed's selected levels and categories and a maximum height
    init(model: FeedModel, kind: Kind, maxHeight: CGFloat) {
        self.model = model
        self.kind = kind
        self.maxHeight = maxHeight
        self._draftLevels = State(initialValue: model.levels)
        self._draftCategories = State(initialValue: model.categories)
    }

    /// Sheet content
    var body: some View {
        return VStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
            self.header
                .mothReportHeight()

            ScrollView(.vertical, showsIndicators: false) {
                self.rows
                    .padding(.bottom, Constants.bottomPadding)
                    .mothReportHeight()
            }
        }
        .padding(.horizontal, Constants.horizontalPadding)
        .padding(.top, Constants.topPadding)
        .mothFittedDetent(
            extra: Constants.topPadding + Constants.spacing,
            maxHeight: self.maxHeight
        )
        .mothSheetBackground(self.theme.colors.background)
    }
}

// MARK: - Parts

private extension FilterSheet {
    /// Rows of the selected filter
    @ViewBuilder
    var rows: some View {
        switch self.kind {
        case .level:
            LevelRows(model: self.model, selection: self.$draftLevels)

        case .category:
            CategoryRows(model: self.model, selection: self.$draftCategories)
        }
    }
}

// MARK: - Header

private extension FilterSheet {
    /// "Reset" / "Level" or "Category" / "Done" header
    var header: some View {
        return HStack {
            Button(Strings.text(Constants.resetKey)) {
                self.draftLevels = []
                self.draftCategories = []
            }

            Spacer()

            Text(verbatim: Strings.text(self.titleKey))
                .font(self.theme.fonts.headline)
                .foregroundColor(self.theme.colors.primaryText)

            Spacer()

            Button {
                self.apply()
                self.dismiss()
            } label: {
                Text(verbatim: Strings.text(Constants.doneKey))
                    .fontWeight(Font.Weight.semibold)
            }
        }
        .font(self.theme.fonts.body)
    }

    /// Sheet title key
    var titleKey: String {
        switch self.kind {
        case .level:
            return Constants.levelTitleKey

        case .category:
            return Constants.categoryTitleKey
        }
    }

    /// Applies the sheet selection to the feed, the feed isn't reloaded without changes
    func apply() {
        switch self.kind {
        case .level:
            guard self.draftLevels != self.model.levels else {
                return
            }

            self.model.levels = self.draftLevels

        case .category:
            guard self.draftCategories != self.model.categories else {
                return
            }

            self.model.categories = self.draftCategories
        }
    }
}

// MARK: - Constants

private extension FilterSheet {
    enum Constants {
        /// "Reset" button key
        static let resetKey = "time.reset"

        /// "Done" button key
        static let doneKey = "feed.done"

        /// Level sheet title key
        static let levelTitleKey = "feed.level.title"

        /// Category sheet title key
        static let categoryTitleKey = "feed.category"

        /// Spacing between the header and the list
        static let spacing: CGFloat = 14

        /// Sheet side padding
        static let horizontalPadding: CGFloat = 16

        /// Sheet top padding below the grabber
        static let topPadding: CGFloat = 20

        /// List bottom padding above the screen edge
        static let bottomPadding: CGFloat = 16
    }
}
#endif
