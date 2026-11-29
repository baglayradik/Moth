#if os(iOS)
import MothCore
import SwiftUI

/// Карточка записи
struct DetailScreen: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Часовой пояс времени записей
    @Environment(\.mothTimeZone) private var timeZone

    /// Показываемая запись
    private let entry: LogEntry

    /// Запуск, в котором создана запись
    private let launch: LogLaunch?

    /// Порог медленного запроса в секундах
    private let slowThreshold: TimeInterval

    /// Создаёт карточку записи, длительность в шапке подсвечивается по порогу
    init(entry: LogEntry, launch: LogLaunch?, slowThreshold: TimeInterval) {
        self.entry = entry
        self.launch = launch
        self.slowThreshold = slowThreshold
    }

    /// Содержимое экрана
    var body: some View {
        let titleKey = self.entry.network == nil ? Constants.titleKey : Constants.requestTitleKey

        return ScrollView {
            VStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
                DetailHeader(entry: self.entry, slowThreshold: self.slowThreshold)

                if let record = self.entry.network {
                    NetworkDetailView(record: record)
                } else {
                    self.metadata

                    if let payload = self.entry.payload {
                        SectionCard(
                            title: Strings.text(Constants.payloadKey),
                            copyText: { return JSONView.text(of: payload.value) }
                        ) {
                            JSONView(value: payload.value)
                        }
                    }
                }

                SectionCard(title: Strings.text(Constants.detailsKey)) {
                    SectionRows(items: self.details) { row in
                        KeyValueRow(key: row.key, value: row.value)
                    }
                }
            }
            .padding(.horizontal, Constants.horizontalInset)
            .padding(.top, Constants.topInset)
            .padding(.bottom, Constants.bottomInset)
        }
        .background(self.theme.colors.background.ignoresSafeArea())
        .navigationTitle(Text(verbatim: Strings.text(titleKey)))
        .navigationBarTitleDisplayMode(NavigationBarItem.TitleDisplayMode.inline)
    }
}

// MARK: - Блоки

private extension DetailScreen {
    /// Строка карточки «Подробности»
    struct DetailRow {
        /// Название
        let key: String

        /// Значение
        let value: String
    }

    /// Метаданные записи в порядке ключей, без метаданных карточки нет
    @ViewBuilder var metadata: some View {
        if self.entry.metadata.isEmpty == false {
            let sorted = self.entry.metadata.sorted { lhs, rhs in return lhs.key < rhs.key }

            SectionCard(title: Strings.text(Constants.metadataKey)) {
                SectionRows(items: sorted) { item in
                    KeyValueRow(key: item.key, value: item.value)
                }
            }
        }
    }

    /// Строки «Подробностей»: у запроса запуск и источник, у записи время, запуск, файл и функция
    var details: [DetailRow] {
        let source = self.entry.source
        let launch = self.launch.map { launch in
            return DetailRow(
                key: Strings.text(Constants.launchKey),
                value: DetailText.launch(launch, timeZone: self.timeZone)
            )
        }
        let file = DetailText.source(source)

        guard self.entry.network == nil else {
            let sourceRow = DetailRow(
                key: Strings.text(Constants.sourceKey),
                value: file
            )

            return [launch, sourceRow].compactMap { row in return row }
        }

        let rows = [
            DetailRow(
                key: Strings.text(Constants.timeKey),
                value: DetailText.fullDate(self.entry.date, timeZone: self.timeZone)
            ),
            launch,
            DetailRow(key: Strings.text(Constants.fileKey), value: file),
            DetailRow(
                key: Strings.text(Constants.functionKey),
                value: source.function
            ),
        ]

        return rows.compactMap { row in return row }
    }
}

// MARK: - Константы

private extension DetailScreen {
    enum Constants {
        /// Ключ названия экрана обычной записи
        static let titleKey = "entry.title"

        /// Ключ названия экрана запроса
        static let requestTitleKey = "entry.request"

        /// Ключ запуска
        static let launchKey = "entry.launch"

        /// Ключ источника
        static let sourceKey = "entry.source"

        /// Ключ метаданных
        static let metadataKey = "entry.metadata"

        /// Ключ нагрузки
        static let payloadKey = "entry.payload"

        /// Ключ подробностей
        static let detailsKey = "entry.details"

        /// Ключ времени
        static let timeKey = "entry.time"

        /// Ключ файла
        static let fileKey = "entry.file"

        /// Ключ функции
        static let functionKey = "entry.function"

        /// Расстояние между карточками
        static let spacing: CGFloat = 12

        /// Поля по краям экрана
        static let horizontalInset: CGFloat = 16

        /// Отступ шапки от навбара
        static let topInset: CGFloat = 8

        /// Отступ последней карточки от низа
        static let bottomInset: CGFloat = 16
    }
}
#endif
