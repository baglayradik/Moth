#if os(iOS)
import MothCore
import SwiftUI

/// Настройки хранения, часового пояса и категорий
struct SettingsScreen: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Модель настроек
    @StateObject private var model: SettingsModel

    /// Категория, для которой запрошено подтверждение очистки
    @State private var clearingCategory: LogCategory?

    /// Текст последней ошибки загрузки или очистки
    @State private var errorText: String?

    /// Часовой пояс времени записей, его читают все экраны просмотрщика
    @Binding private var timeZone: TimeZone

    /// Создаёт экран по логгеру и привязке к часовому поясу
    init(store: any LogStore, timeZone: Binding<TimeZone>) {
        self._model = StateObject(wrappedValue: SettingsModel(store: store))
        self._timeZone = timeZone
    }

    /// Содержимое экрана
    var body: some View {
        return ScrollView {
            VStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
                if let errorText = self.errorText {
                    Text(verbatim: errorText)
                        .font(self.theme.fonts.caption)
                        .foregroundColor(self.theme.colors.levels.error)
                }

                self.storageCard
                self.displayCard

                ForEach(self.model.categories, id: \.self) { category in
                    self.card(for: category)
                }
            }
            .padding(.horizontal, Constants.horizontalInset)
            .padding(.top, Constants.topInset)
            .padding(.bottom, Constants.bottomInset)
        }
        .background(self.theme.colors.background.ignoresSafeArea())
        .navigationTitle(Text(verbatim: Strings.text(Constants.titleKey)))
        .navigationBarTitleDisplayMode(NavigationBarItem.TitleDisplayMode.inline)
        .task {
            await self.reload()
        }
        .alert(
            Strings.text(Constants.clearTitleKey),
            isPresented: self.isConfirmationPresented,
            presenting: self.clearingCategory
        ) { _ in
            Button(Strings.text(Constants.cancelKey), role: ButtonRole.cancel) {}

            Button(Strings.text(Constants.clearActionKey), role: ButtonRole.destructive) {
                self.clearSelectedCategory()
            }
        } message: { category in
            Text(
                verbatim: String(format: Strings.text(Constants.clearConfirmKey), category.rawValue)
            )
        }
    }
}

// MARK: - Хранение и отображение

private extension SettingsScreen {
    /// Строка карточки «Хранение»
    enum StorageRow: CaseIterable {
        /// Возраст записей
        case age

        /// Размер журнала
        case size
    }

    /// Карточка «Хранение»: возраст записей, размер журнала и занятое место
    var storageCard: some View {
        return SectionCard(title: Strings.text(Constants.storageKey)) {
            VStack(alignment: HorizontalAlignment.leading, spacing: CGFloat.zero) {
                SectionRows(items: StorageRow.allCases) { row in
                    self.storageRow(row)
                        .font(self.theme.fonts.body)
                        .padding(.vertical, Constants.rowVerticalPadding)
                }

                if let used = self.model.usedSize {
                    Text(
                        verbatim: SettingsModel.usedText(
                            used,
                            limit: self.model.retention.maxSize?.bytes
                        )
                    )
                    .font(self.theme.fonts.caption)
                    .foregroundColor(self.theme.colors.secondaryText)
                    .padding(.top, Constants.usedTopPadding)
                }
            }
        }
    }

    /// Строка карточки «Хранение» по её виду
    @ViewBuilder func storageRow(_ row: StorageRow) -> some View {
        switch row {
        case .age:
            self.picker(
                Constants.ageKey,
                selection: self.retentionBinding(\.maxAge?.seconds) { maxAge in
                    try await self.model.setMaxAge(maxAge)
                },
                options: SettingsModel.ageOptions(including: self.model.retention.maxAge?.seconds),
                text: { maxAge in return SettingsModel.ageText(maxAge) }
            )

        case .size:
            self.picker(
                Constants.sizeKey,
                selection: self.retentionBinding(\.maxSize?.bytes) { maxSize in
                    try await self.model.setMaxSize(maxSize)
                },
                options: SettingsModel.sizeOptions(including: self.model.retention.maxSize?.bytes),
                text: { maxSize in return SettingsModel.sizeText(maxSize) }
            )
        }
    }

    /// Карточка «Отображение» с часовым поясом
    var displayCard: some View {
        return SectionCard(title: Strings.text(Constants.displayKey)) {
            self.picker(
                Constants.timeZoneKey,
                selection: self.timeZoneBinding,
                options: self.model.timeZoneOptions(selected: self.timeZone),
                text: { identifier in return SettingsModel.timeZoneTitle(identifier) }
            )
            .font(self.theme.fonts.body)
            .padding(.vertical, Constants.rowVerticalPadding)
        }
    }

    /// Строка с подписью слева и меню выбора значения справа
    func picker<Value: Hashable>(
        _ key: String,
        selection: Binding<Value>,
        options: [Value],
        text: @escaping (Value) -> String
    ) -> some View {
        return HStack(spacing: Constants.pickerSpacing) {
            Text(verbatim: Strings.text(key))
                .foregroundColor(self.theme.colors.primaryText)

            Spacer(minLength: Constants.pickerSpacing)

            Menu {
                Picker(selection: selection) {
                    ForEach(options, id: \.self) { option in
                        Text(verbatim: text(option)).tag(option)
                    }
                } label: {
                    EmptyView()
                }
            } label: {
                HStack(spacing: Constants.chevronSpacing) {
                    Text(verbatim: text(selection.wrappedValue))

                    Image(systemName: Constants.chevronImage)
                        .imageScale(Image.Scale.small)
                }
                .foregroundColor(self.theme.colors.secondaryText)
            }
        }
    }

    /// Привязка к лимиту хранения: читает модель, запись сохраняет лимит и показывает ошибку
    func retentionBinding<Value: Sendable>(
        _ keyPath: KeyPath<LogRetention, Value>,
        save: @escaping (Value) async throws -> Void
    ) -> Binding<Value> {
        return Binding(
            get: { return self.model.retention[keyPath: keyPath] },
            set: { value in
                Task {
                    do {
                        try await save(value)
                        self.errorText = nil
                    } catch {
                        self.errorText = error.localizedDescription
                    }
                }
            }
        )
    }

    /// Привязка меню к идентификатору часового пояса, неизвестный идентификатор не сохраняется
    var timeZoneBinding: Binding<String> {
        return Binding(
            get: { return self.timeZone.identifier },
            set: { identifier in
                guard let timeZone = TimeZone(identifier: identifier) else {
                    return
                }

                self.timeZone = timeZone
            }
        )
    }
}

// MARK: - Строки

private extension SettingsScreen {
    /// Строка карточки категории
    enum Row: CaseIterable {
        /// Переключатель записи в журнал
        case storage

        /// Переключатель вывода в консоль
        case console

        /// Красная кнопка очистки
        case clear
    }

    /// Карточка категории «network · 842 записи» с переключателями и очисткой
    func card(for category: LogCategory) -> some View {
        let title = SettingsModel.title(for: category, count: self.model.counts[category])

        return SectionCard(title: title) {
            SectionRows(items: Row.allCases) { row in
                self.row(row, for: category)
                    .font(self.theme.fonts.body)
                    .padding(.vertical, Constants.rowVerticalPadding)
            }
        }
    }

    /// Строка карточки по её виду
    @ViewBuilder func row(_ row: Row, for category: LogCategory) -> some View {
        switch row {
        case .storage:
            self.toggle(Constants.recordKey, output: LogOutput.storage, for: category)

        case .console:
            self.toggle(Constants.consoleKey, output: LogOutput.console, for: category)

        case .clear:
            Button {
                self.clearingCategory = category
            } label: {
                Text(verbatim: Strings.text(Constants.clearKey))
                    .foregroundColor(self.theme.colors.levels.error)
                    .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
        }
    }

    /// Переключатель вывода, цвет включённого – `accent` темы
    func toggle(_ key: String, output: LogOutput, for category: LogCategory) -> some View {
        return Toggle(isOn: self.binding(output, for: category)) {
            Text(verbatim: Strings.text(key))
                .foregroundColor(self.theme.colors.primaryText)
        }
        .tint(self.theme.colors.accent)
    }

    /// Привязка переключателя, которая читает и пишет настройку логгера напрямую
    func binding(_ output: LogOutput, for category: LogCategory) -> Binding<Bool> {
        return Binding(
            get: { return self.model.isEnabled(output, for: category) },
            set: { self.model.setEnabled($0, output: output, for: category) }
        )
    }

    /// Привязка показа подтверждения, закрытие сбрасывает категорию
    var isConfirmationPresented: Binding<Bool> {
        return Binding(
            get: { return self.clearingCategory != nil },
            set: { isPresented in
                if isPresented == false {
                    self.clearingCategory = nil
                }
            }
        )
    }

    /// Перечитывает категории и счётчики, ошибку показывает над карточками
    func reload() async {
        do {
            try await self.model.reload()
            self.errorText = nil
        } catch {
            self.errorText = error.localizedDescription
        }
    }

    /// Очищает выбранную категорию, ошибку показывает над карточками
    func clearSelectedCategory() {
        guard let category = self.clearingCategory else {
            return
        }

        Task {
            do {
                try await self.model.clear(category: category)
                self.errorText = nil
            } catch {
                self.errorText = error.localizedDescription
            }
        }
    }
}

// MARK: - Константы

private extension SettingsScreen {
    enum Constants {
        /// Ключ названия экрана
        static let titleKey = "settings.title"

        /// Ключ переключателя записи
        static let recordKey = "settings.record"

        /// Ключ переключателя вывода в консоль
        static let consoleKey = "settings.console"

        /// Ключ очистки категории
        static let clearKey = "settings.clear"

        /// Ключ текста подтверждения очистки
        static let clearConfirmKey = "settings.clear.confirm"

        /// Ключ заголовка подтверждения очистки
        static let clearTitleKey = "settings.clear.title"

        /// Ключ кнопки отмены подтверждения
        static let cancelKey = "alert.cancel"

        /// Ключ кнопки очистки в подтверждении
        static let clearActionKey = "alert.clear"

        /// Ключ заголовка карточки хранения
        static let storageKey = "settings.storage"

        /// Ключ строки возраста записей
        static let ageKey = "settings.storage.age"

        /// Ключ строки размера журнала
        static let sizeKey = "settings.storage.size"

        /// Ключ заголовка карточки отображения
        static let displayKey = "settings.display"

        /// Ключ строки часового пояса
        static let timeZoneKey = "settings.timeZone"

        /// Значок меню выбора
        static let chevronImage = "chevron.up.chevron.down"

        /// Расстояние между подписью и значением строки выбора
        static let pickerSpacing: CGFloat = 12

        /// Расстояние между значением и значком меню
        static let chevronSpacing: CGFloat = 4

        /// Отступ подписи занятого места от строк
        static let usedTopPadding: CGFloat = 4

        /// Расстояние между карточками
        static let spacing: CGFloat = 12

        /// Поля по краям экрана
        static let horizontalInset: CGFloat = 16

        /// Отступ первой карточки от навбара
        static let topInset: CGFloat = 8

        /// Отступ последней карточки от низа
        static let bottomInset: CGFloat = 16

        /// Вертикальный отступ строки
        static let rowVerticalPadding: CGFloat = 11
    }
}

// MARK: - Превью

#if DEBUG
struct SettingsScreen_Previews: PreviewProvider {
    /// Логгер в памяти с записями трёх категорий
    private static let store: Moth = {
        let store = Moth(
            configuration: Moth.Configuration(
                storage: Moth.Storage.inMemory(limit: Constants.storageLimit),
                sinks: []
            )
        )

        for index in 0..<Constants.entryCount {
            store.info(String(index), category: LogCategory.network)
        }

        store.info(Constants.message, category: LogCategory.analytics)

        return store
    }()

    static var previews: some View {
        return ForEach(MothTheme.previewVariants, id: \.name) { variant in
            NavigationView {
                SettingsScreen(
                    store: SettingsScreen_Previews.store,
                    timeZone: Binding.constant(TimeZone.current)
                )
            }
            .mothTheme(variant.theme)
            .preferredColorScheme(variant.scheme)
            .previewDisplayName(variant.name)
        }
    }
}

private extension SettingsScreen_Previews {
    enum Constants {
        /// Лимит хранилища превью
        static let storageLimit = 100

        /// Число сетевых записей превью
        static let entryCount = 3

        /// Сообщение аналитики
        static let message = "Event app_open"
    }
}
#endif
#endif
