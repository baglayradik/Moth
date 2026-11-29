#if os(iOS)
import MothCore
import SwiftUI

/// Экран ленты
struct FeedScreen: View {
    /// Тема из окружения
    @Environment(\.mothTheme) var theme

    /// Часовой пояс времени записей
    @Environment(\.mothTimeZone) var timeZone

    /// Модель ленты
    @ObservedObject var model: FeedModel

    /// Модель выгрузки журнала в файл
    @StateObject var exportModel: ExportModel

    /// Показан ли запрос подтверждения очистки журнала
    @State var isClearConfirmationPresented = false

    /// Открыт ли экран настроек
    @State var isSettingsPresented = false


    /// Файл, который показан в системном листе
    @State var sharedURL: URL?

    /// Показан ли системный лист «Поделиться»
    @State var isSharePresented = false

    /// Заголовок алерта выгрузки, пока он задан, алерт показан
    @State var shareAlertTitle: String?

    /// Текст алерта выгрузки, nil – только заголовок
    @State var shareAlertMessage: String?

    /// Последнее сообщённое модели положение «у начала», шлётся только при смене
    @State var isAtTopReported = true

    /// Идёт ли прокрутка ленты, включая доводку после отпускания пальца
    @State var isScrolling = false

    /// Отложенный сброс признака прокрутки, перезапускается при каждом сдвиге ленты
    @State var scrollIdleTask: Task<Void, Never>?

    /// Открытая шторка фильтра или времени
    @State var activeSheet: Sheet?

    /// Высота экрана ленты, от неё считается наибольшая высота шторок
    @State var screenHeight: CGFloat = .zero

    /// Замыкание кнопки закрытия, nil – кнопки нет
    let onDone: (() -> Void)?

    /// Создаёт экран по модели ленты
    init(model: FeedModel, onDone: (() -> Void)? = nil) {
        self.model = model
        self.onDone = onDone
        self._exportModel = StateObject(wrappedValue: ExportModel(store: model.store))
    }

    /// Содержимое экрана
    var body: some View {
        return self.list
            .mothReportHeight()
            .mothOnHeightChange { height in
                self.screenHeight = height
            }
            .background(self.theme.colors.background.ignoresSafeArea())
            .safeAreaInset(edge: VerticalEdge.bottom) {
                self.bottomBar
            }
            .mothNavigationDestination(isPresented: self.$isSettingsPresented) {
                SettingsScreen(store: self.model.store, timeZone: self.timeZoneBinding)
            }
            .navigationTitle(Text(verbatim: Strings.text(Constants.titleKey)))
            .navigationBarTitleDisplayMode(NavigationBarItem.TitleDisplayMode.inline)
            .toolbar {
                ToolbarItem(placement: ToolbarItemPlacement.cancellationAction) {
                    self.closeButton
                }

                ToolbarItem(placement: ToolbarItemPlacement.primaryAction) {
                    self.shareMenu
                }
            }
            // Шторка висит на экране, а не на ленте: обновление ленты новыми записями её не закрывает
            .sheet(item: self.$activeSheet) { sheet in
                self.sheetContent(sheet)
                    .mothTheme(self.theme)
                    .environment(\.mothTimeZone, self.timeZone)
            }
            .sheet(isPresented: self.$isSharePresented) {
                if let url = self.sharedURL {
                    ShareActivityView(items: [url])
                }
            }
            .alert(
                self.shareAlertTitle ?? String(),
                isPresented: self.isShareAlertPresented
            ) {
                Button(Strings.text(Constants.okKey)) {}
            } message: {
                if let message = self.shareAlertMessage {
                    Text(verbatim: message)
                }
            }
            .alert(
                Strings.text(Constants.clearTitleKey),
                isPresented: self.$isClearConfirmationPresented
            ) {
                Button(Strings.text(Constants.cancelKey), role: ButtonRole.cancel) {}

                Button(Strings.text(Constants.clearActionKey), role: ButtonRole.destructive) {
                    self.clearJournal()
                }
            } message: {
                Text(verbatim: Strings.text(Constants.clearConfirmKey))
            }
            .onAppear {
                self.model.setVisible(true)
            }
            .onDisappear {
                self.model.setVisible(false)
            }
    }
}

// MARK: - Шторки

extension FeedScreen {
    /// Шторка ленты
    enum Sheet: Identifiable, Hashable {
        /// Шторка уровня или категории
        case filter(FilterSheet.Kind)

        /// Шторка времени
        case time

        /// Идентификатор для показа шторки
        var id: Sheet {
            return self
        }
    }
}

private extension FeedScreen {
    /// Привязка часового пояса для настроек, запись сохраняет его в логгере
    var timeZoneBinding: Binding<TimeZone> {
        return Binding(
            get: { return self.model.timeZone },
            set: { timeZone in self.model.setTimeZone(timeZone) }
        )
    }

    /// Содержимое открытой шторки
    @ViewBuilder
    func sheetContent(_ sheet: Sheet) -> some View {
        switch sheet {
        case let .filter(kind):
            FilterSheet(model: self.model, kind: kind, maxHeight: self.sheetMaxHeight)

        case .time:
            TimeSheet(model: self.model, maxHeight: self.sheetMaxHeight)
        }
    }
}

// MARK: - Лента

private extension FeedScreen {
    /// Прокручиваемая лента: метка начала, капсулы, баннер, записи и плашка новых записей
    var list: some View {
        return ScrollViewReader { proxy in
            self.trackingTop(
                ScrollView {
                    // В ленивом стеке смещение метки сбрасывается и при возврате не приходит
                    VStack(spacing: .zero) {
                        self.topMarker

                        LazyVStack(
                            alignment: HorizontalAlignment.leading,
                            spacing: Constants.cardSpacing
                        ) {
                            self.filterBar
                            self.banner
                            self.rows
                        }
                        .padding(.bottom, Constants.listBottomPadding)
                    }
                    .background(self.touchObserver)
                }
                .mothDismissesKeyboardOnScroll(),
                proxy: proxy
            )
            .alert(
                Strings.text(Constants.errorKey),
                isPresented: self.isErrorPresented
            ) {
                Button(Strings.text(Constants.okKey)) {}
            } message: {
                Text(verbatim: self.model.errorText ?? String())
            }
        }
    }

    /// Секции запусков с карточками, пустое состояние и индикатор подгрузки
    @ViewBuilder var rows: some View {
        if self.model.items.isEmpty && self.model.isLoading == false {
            Text(verbatim: Strings.text(Constants.emptyKey))
                .font(self.theme.fonts.body)
                .foregroundColor(self.theme.colors.secondaryText)
                .frame(maxWidth: CGFloat.infinity)
                .padding(.top, Constants.emptyTopPadding)
        }

        let separators = self.model.separators

        let slowThreshold = self.model.store.slowRequestThreshold

        ForEach(self.model.items) { entry in
            // Одна вью на запись, иначе ленивый стек при каждом обновлении обходит все записи
            VStack(alignment: HorizontalAlignment.leading, spacing: Constants.cardSpacing) {
                if let separator = separators[entry.id] {
                    self.sectionHeader(separator)
                }

                NavigationLink(
                    destination: DetailScreen(
                        entry: entry,
                        launch: self.model.launches[entry.launchID],
                        slowThreshold: slowThreshold
                    )
                ) {
                    LogRow(entry: entry, slowThreshold: slowThreshold)
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.horizontal, Constants.cardInset)
                .onAppear {
                    Task {
                        await self.model.loadMoreIfNeeded(after: entry)
                    }
                }
            }
        }

        if self.model.isLoading {
            ProgressView()
                .frame(maxWidth: CGFloat.infinity)
                .padding(.top, Constants.cardSpacing)
        }
    }

    /// Заголовок секции: «Запуск версия (сборка)» и дата серым, без версии – только дата
    func sectionHeader(_ separator: FeedModel.LaunchSeparator) -> some View {
        let date = TimeFormatter(date: separator.date, timeZone: self.timeZone).dateShortTime
        let titleFont = self.theme.fonts.title.weight(Font.Weight.bold)
        let title = separator.version.map { version in
            return Text(verbatim: String(format: Strings.text(Constants.launchKey), version))
                .font(titleFont)
                .foregroundColor(self.theme.colors.primaryText)
                + Text(verbatim: Constants.headerGap)
                + Text(verbatim: date)
                .font(self.theme.fonts.subheadline.weight(Font.Weight.medium))
                .foregroundColor(self.theme.colors.secondaryText)
        } ?? Text(verbatim: date)
            .font(titleFont)
            .foregroundColor(self.theme.colors.primaryText)

        return title
            .padding(.horizontal, Constants.headerInset)
            .padding(.top, Constants.headerTopPadding)
            .padding(.bottom, Constants.headerBottomPadding)
            .accessibilityAddTraits(AccessibilityTraits.isHeader)
    }
}

// MARK: - Алерт ошибки

private extension FeedScreen {
    /// Привязка показа алерта ошибки ленты, закрытие сбрасывает ошибку
    var isErrorPresented: Binding<Bool> {
        return Binding(
            get: { return self.model.errorText != nil },
            set: { isPresented in
                if isPresented == false {
                    self.model.errorText = nil
                }
            }
        )
    }
}

// MARK: - Шторки

private extension FeedScreen {
    /// Наибольшая высота шторок – доля высоты экрана, выше неё содержимое прокручивается
    var sheetMaxHeight: CGFloat {
        return self.screenHeight * Constants.sheetHeightRatio
    }
}

// MARK: - Клавиатура

private extension View {
    /// Прокрутка ленты сразу убирает клавиатуру поиска на iOS 16 и новее, на iOS 15 – как обычно
    @ViewBuilder
    func mothDismissesKeyboardOnScroll() -> some View {
        if #available(iOS 16, *) {
            self.scrollDismissesKeyboard(ScrollDismissesKeyboardMode.immediately)
        } else {
            self
        }
    }
}

// MARK: - Константы

private extension FeedScreen {
    enum Constants {
        /// Доля высоты экрана, выше которой шторка не растёт
        static let sheetHeightRatio: CGFloat = 0.6

        /// Ключ заголовка навбара
        static let titleKey = "feed.title"

        /// Ключ заголовка секции запуска с версией
        static let launchKey = "feed.launch"

        /// Ключ пустого состояния
        static let emptyKey = "feed.empty"

        /// Ключ заголовка алерта ошибки ленты
        static let errorKey = "feed.error"

        /// Ключ кнопки закрытия алерта
        static let okKey = "feed.share.ok"

        /// Ключ текста подтверждения очистки
        static let clearConfirmKey = "feed.clear.confirm"

        /// Ключ заголовка подтверждения очистки журнала
        static let clearTitleKey = "feed.clear.title"

        /// Ключ кнопки отмены подтверждения
        static let cancelKey = "alert.cancel"

        /// Ключ кнопки очистки в подтверждении
        static let clearActionKey = "alert.clear"

        /// Расстояние между карточками
        static let cardSpacing: CGFloat = 6

        /// Поля карточек по краям
        static let cardInset: CGFloat = 16

        /// Поля заголовка секции по краям
        static let headerInset: CGFloat = 20

        /// Отступ заголовка секции сверху
        static let headerTopPadding: CGFloat = 10

        /// Отступ заголовка секции снизу, вместе с расстоянием карточек – 10
        static let headerBottomPadding: CGFloat = 4

        /// Зазор между заголовком секции и датой
        static let headerGap = "  "

        /// Отступ ленты снизу над нижней панелью
        static let listBottomPadding: CGFloat = 12

        /// Отступ пустого состояния сверху
        static let emptyTopPadding: CGFloat = 48
    }
}
#endif
