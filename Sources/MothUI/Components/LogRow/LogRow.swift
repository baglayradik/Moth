#if os(iOS)
import MothCore
import SwiftUI

/// Карточка ленты
struct LogRow: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Часовой пояс времени записей
    @Environment(\.mothTimeZone) private var timeZone

    /// Запись лога
    private let entry: LogEntry

    /// Порог медленного запроса в секундах
    private let slowThreshold: TimeInterval

    /// Создаёт строку записи, длительность подсвечивается по порогу медленных запросов
    init(entry: LogEntry, slowThreshold: TimeInterval) {
        self.entry = entry
        self.slowThreshold = slowThreshold
    }

    /// Содержимое строки
    var body: some View {
        let colors = self.theme.colors
        let content = LogRow.Props.make(entry: self.entry, slowThreshold: self.slowThreshold)

        return VStack(alignment: HorizontalAlignment.leading, spacing: Constants.subtitleSpacing) {
            HStack(spacing: Constants.titleSpacing) {
                MaskedText(content.title)
                    .font(self.theme.fonts.subheadline.weight(Font.Weight.semibold))
                    .foregroundColor(colors.primaryText)
                    .lineLimit(Constants.lineLimit)
                    .truncationMode(Text.TruncationMode.tail)

                Spacer()

                Text(verbatim: self.timeText)
                    .font(self.theme.fonts.monospacedCaption)
                    .foregroundColor(colors.secondaryText)
                    .fixedSize()
            }

            HStack(alignment: VerticalAlignment.center, spacing: Constants.titleSpacing) {
                CategoryLine(
                    category: content.category,
                    detail: content.subtitle,
                    lineLimit: Constants.lineLimit
                )
                .font(self.theme.fonts.caption)

                if let level = content.level {
                    Spacer()

                    LogRow.Badges(items: [level])
                }
            }

            if content.badges.isEmpty == false {
                LogRow.Badges(items: content.badges)
                    .padding(.top, Constants.badgesTopPadding)
            }
        }
        .padding(Constants.padding)
        .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
        .background(colors.surface)
        .mothCategoryStripe(colors.color(for: self.entry.category))
        .cornerRadius(Constants.cornerRadius)
        .accessibilityElement(children: AccessibilityChildBehavior.combine)
    }
}

// MARK: - Помощники

private extension LogRow {
    /// Время записи с миллисекундами
    @MainActor var timeText: String {
        return TimeFormatter(date: self.entry.date, timeZone: self.timeZone).entry
    }
}

// MARK: - Константы

private extension LogRow {
    enum Constants {
        /// Число строк заголовка и подзаголовка
        static let lineLimit = 1

        /// Расстояние между заголовком и временем
        static let titleSpacing: CGFloat = 7

        /// Расстояние между заголовком и подзаголовком
        static let subtitleSpacing: CGFloat = 1

        /// Отступ бейджей от подзаголовка
        static let badgesTopPadding: CGFloat = 6

        /// Радиус скругления карточки
        static let cornerRadius: CGFloat = 14

        /// Внутренние отступы карточки, слева с учётом полосы категории
        static let padding = EdgeInsets(
            top: 9,
            leading: 13 + CategoryLine.stripeWidth,
            bottom: 9,
            trailing: 12
        )
    }
}

// MARK: - Превью

#if DEBUG
struct LogRow_Previews: PreviewProvider {
    /// Запись с заданной нагрузкой для превью
    private static func entry(
        level: LogLevel,
        category: LogCategory,
        message: String,
        payload: AnyLogPayload?
    ) -> LogEntry {
        return LogEntry(
            launchID: UUID(),
            level: level,
            category: category,
            message: message,
            source: LogSource(file: "Preview.swift", function: "previews", line: 1),
            payload: payload
        )
    }

    static var previews: some View {
        let network = NetworkRecord(
            request: NetworkRecord.Request(
                url: "https://api.example.com/v1/items",
                method: "POST",
                headers: [:],
                body: nil
            ),
            response: NetworkRecord.Response(
                statusCode: 500,
                headers: [:],
                body: nil,
                decodingError: nil
            ),
            failure: nil,
            duration: 3.4,
            serializationDuration: nil
        )

        var yellow = MothTheme.Colors.system
        yellow.accent = Color.yellow

        let themes = [
            (ColorScheme.light, MothTheme.system),
            (ColorScheme.dark, MothTheme.system),
            (
                ColorScheme.light,
                MothTheme(
                    colors: yellow,
                    fonts: MothTheme.Fonts.custom(
                        regular: "Georgia",
                        semibold: "Georgia-Bold",
                        monospaced: "Courier"
                    )
                )
            )
        ]

        return ForEach(Array(themes.enumerated()), id: \.offset) { _, pair in
            VStack {
                LogRow(
                    entry: LogRow_Previews.entry(
                        level: LogLevel.info,
                        category: LogCategory.general,
                        message: "Opened screen, phone ***67",
                        payload: nil
                    ),
                    slowThreshold: 1
                )
                LogRow(
                    entry: LogRow_Previews.entry(
                        level: LogLevel.error,
                        category: LogCategory.network,
                        message: "POST /v1/items",
                        payload: AnyLogPayload(network)
                    ),
                    slowThreshold: 1
                )
            }
            .padding()
            .mothTheme(pair.1)
            .preferredColorScheme(pair.0)
        }
    }
}
#endif
#endif
