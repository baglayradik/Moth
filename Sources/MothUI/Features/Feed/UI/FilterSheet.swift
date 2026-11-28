#if os(iOS)
import MothCore
import SwiftUI

/// Шторка «Уровень» или «Категория»
struct FilterSheet: View {
    /// Фильтр, который выбирается в шторке
    enum Kind {
        /// Уровни записей
        case level

        /// Категории записей
        case category
    }

    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Закрытие шторки
    @Environment(\.dismiss) private var dismiss

    /// Модель ленты, её фильтры меняются только по «Готово»
    @ObservedObject private var model: FeedModel

    /// Фильтр шторки
    private let kind: Kind

    /// Уровни, выбранные в шторке до «Готово», пустой набор – все уровни
    @State private var draftLevels: Set<LogLevel>

    /// Категории, выбранные в шторке до «Готово», пустой набор – все категории
    @State private var draftCategories: Set<LogCategory>

    /// Наибольшая высота шторки, выше неё список прокручивается
    private let maxHeight: CGFloat

    /// Создаёт шторку с выбранными в ленте уровнями и категориями и наибольшей высотой
    init(model: FeedModel, kind: Kind, maxHeight: CGFloat) {
        self.model = model
        self.kind = kind
        self.maxHeight = maxHeight
        self._draftLevels = State(initialValue: model.levels)
        self._draftCategories = State(initialValue: model.categories)
    }

    /// Содержимое шторки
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

// MARK: - Части

private extension FilterSheet {
    /// Строки выбранного фильтра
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

// MARK: - Шапка

private extension FilterSheet {
    /// Шапка «Сбросить» / «Уровень» или «Категория» / «Готово»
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

    /// Ключ заголовка шторки
    var titleKey: String {
        switch self.kind {
        case .level:
            return Constants.levelTitleKey

        case .category:
            return Constants.categoryTitleKey
        }
    }

    /// Применяет выбор шторки к ленте, без изменений лента не перечитывается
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

// MARK: - Константы

private extension FilterSheet {
    enum Constants {
        /// Ключ кнопки «Сбросить»
        static let resetKey = "time.reset"

        /// Ключ кнопки «Готово»
        static let doneKey = "feed.done"

        /// Ключ заголовка шторки уровня
        static let levelTitleKey = "feed.level.title"

        /// Ключ заголовка шторки категории
        static let categoryTitleKey = "feed.category"

        /// Расстояние между шапкой и списком
        static let spacing: CGFloat = 14

        /// Отступы шторки по краям
        static let horizontalPadding: CGFloat = 16

        /// Отступ шторки сверху, под ручкой
        static let topPadding: CGFloat = 20

        /// Отступ списка снизу, над краем экрана
        static let bottomPadding: CGFloat = 16
    }
}
#endif
