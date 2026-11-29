#if os(iOS)
import MothCore
import SwiftUI

// MARK: - Нижняя панель

extension FeedScreen {
    /// Поле поиска в стеклянной капсуле и круглая кнопка «…» над затуханием ленты
    var bottomBar: some View {
        return HStack(spacing: Constants.spacing) {
            self.searchField
            self.moreMenu
        }
        .padding(.horizontal, Constants.inset)
        .padding(.top, Constants.topPadding)
        .padding(.bottom, Constants.bottomPadding)
        .background(self.fade)
    }

    /// Очищает журнал, ошибку показывает алертом ленты
    func clearJournal() {
        Task {
            do {
                try await self.model.clearJournal()
            } catch {
                self.model.errorText = error.localizedDescription
            }
        }
    }
}

// MARK: - Переход по флагу

extension View {
    /// Переход по флагу: на iOS 16 и новее navigationDestination, на iOS 15 – скрытая ссылка
    @ViewBuilder
    func mothNavigationDestination<Destination: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        if #available(iOS 16, *) {
            self.navigationDestination(isPresented: isPresented, destination: destination)
        } else {
            self.background(
                NavigationLink(destination: destination(), isActive: isPresented) {
                    EmptyView()
                }
                .hidden()
            )
        }
    }
}

// MARK: - Части

private extension FeedScreen {
    /// Поле поиска по тексту модели с кнопкой очистки
    var searchField: some View {
        return HStack(spacing: Constants.searchSpacing) {
            Image(systemName: Constants.searchIcon)
                .foregroundColor(self.theme.colors.secondaryText)

            TextField(Strings.text(Constants.searchKey), text: self.$model.searchText)
                .foregroundColor(self.theme.colors.primaryText)
                .disableAutocorrection(true)
                .textInputAutocapitalization(TextInputAutocapitalization.never)
                .submitLabel(SubmitLabel.search)

            if self.model.searchText.isEmpty == false {
                Button {
                    self.model.searchText = String()
                } label: {
                    Image(systemName: Constants.clearSearchIcon)
                        .foregroundColor(self.theme.colors.secondaryText)
                }
                .accessibilityLabel(Text(verbatim: Strings.text(Constants.clearSearchKey)))
            }
        }
        .font(self.theme.fonts.body)
        .padding(.horizontal, Constants.searchPadding)
        .frame(minHeight: Constants.height)
        .mothGlass(in: Capsule())
    }

    /// Круглая кнопка «…»: порядок, настройки и очистка журнала
    var moreMenu: some View {
        return Menu {
            Picker(selection: self.$model.order) {
                Text(verbatim: Strings.text(Constants.newestKey)).tag(LogOrder.newestFirst)
                Text(verbatim: Strings.text(Constants.oldestKey)).tag(LogOrder.oldestFirst)
            } label: {
                Label(Strings.text(Constants.orderKey), systemImage: Constants.orderIcon)
            }
            // Порядок – подменю с иконкой, как соседние пункты, иначе текст пунктов не на одной линии
            .pickerStyle(MenuPickerStyle())

            Button {
                self.isSettingsPresented = true
            } label: {
                Label(Strings.text(Constants.settingsKey), systemImage: Constants.settingsIcon)
            }

            Divider()

            Button(role: ButtonRole.destructive) {
                self.isClearConfirmationPresented = true
            } label: {
                Label(Strings.text(Constants.clearKey), systemImage: Constants.clearIcon)
            }
        } label: {
            Image(systemName: Constants.moreIcon)
                .font(self.theme.fonts.body.weight(Font.Weight.semibold))
                .foregroundColor(self.theme.colors.primaryText)
                .frame(width: Constants.height, height: Constants.height)
                .mothGlass(in: Circle())
        }
        .accessibilityLabel(Text(verbatim: Strings.text(Constants.menuKey)))
    }

    /// Затухание ленты под панелью к цвету фона
    var fade: some View {
        let background = self.theme.colors.background

        return LinearGradient(
            colors: [background.opacity(.zero), background],
            startPoint: UnitPoint.top,
            endPoint: UnitPoint.bottom
        )
        .padding(.top, -Constants.fadeExtent)
        .ignoresSafeArea(edges: Edge.Set.bottom)
        .allowsHitTesting(false)
    }
}

// MARK: - Константы

private extension FeedScreen {
    enum Constants {
        /// Ключ подсказки поля поиска
        static let searchKey = "feed.search"

        /// Ключ озвучки очистки поиска
        static let clearSearchKey = "feed.search.clear"

        /// Ключ озвучки кнопки «…»
        static let menuKey = "feed.menu"

        /// Ключ выбора порядка
        static let orderKey = "feed.order"

        /// Ключ порядка «сначала новые»
        static let newestKey = "feed.order.newest"

        /// Ключ порядка «сначала старые»
        static let oldestKey = "feed.order.oldest"

        /// Ключ пункта настроек
        static let settingsKey = "feed.settings"

        /// Ключ очистки журнала
        static let clearKey = "feed.clear"

        /// Значок поиска
        static let searchIcon = "magnifyingglass"

        /// Значок очистки поиска
        static let clearSearchIcon = "xmark.circle.fill"

        /// Значок кнопки «…»
        static let moreIcon = "ellipsis"

        /// Значок настроек
        static let settingsIcon = "gearshape"

        /// Значок порядка записей
        static let orderIcon = "arrow.up.arrow.down"

        /// Значок очистки журнала
        static let clearIcon = "trash"

        /// Высота поля и диаметр кнопки
        static let height: CGFloat = 50

        /// Расстояние между полем и кнопкой
        static let spacing: CGFloat = 10

        /// Расстояние между значком и текстом поля
        static let searchSpacing: CGFloat = 8

        /// Горизонтальный отступ внутри поля
        static let searchPadding: CGFloat = 18

        /// Поля панели по краям
        static let inset: CGFloat = 16

        /// Отступ панели сверху
        static let topPadding: CGFloat = 8

        /// Отступ панели над нижним краем безопасной области
        static let bottomPadding: CGFloat = 8

        /// На сколько затухание поднимается над панелью
        static let fadeExtent: CGFloat = 40
    }
}
#endif
