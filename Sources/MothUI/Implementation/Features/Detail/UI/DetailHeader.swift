#if os(iOS)
import MothCore
import SwiftUI

/// Шапка-карточка записи
struct DetailHeader: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Часовой пояс времени записей
    @Environment(\.mothTimeZone) private var timeZone

    /// Запись лога
    let entry: LogEntry

    /// Порог медленного запроса в секундах
    let slowThreshold: TimeInterval

    /// Содержимое шапки
    var body: some View {
        let colors = self.theme.colors
        let content = LogRow.Props.make(entry: self.entry, slowThreshold: self.slowThreshold)
        let origin = self.entry.network.map { record in
            return DetailText.origin(of: record.request.url)
        }

        return VStack(
            alignment: .leading,
            spacing: Constants.subtitleSpacing
        ) {
            HStack(
                alignment: VerticalAlignment.firstTextBaseline,
                spacing: Constants.titleSpacing
            ) {
                MaskedText(content.title)
                    .font(self.theme.fonts.headline.weight(Font.Weight.bold))
                    .foregroundColor(colors.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(EnabledTextSelectability.enabled)
                    .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)

                Text(verbatim: TimeFormatter(date: self.entry.date, timeZone: self.timeZone).entry)
                    .font(self.theme.fonts.monospacedCaption)
                    .foregroundColor(colors.secondaryText)
                    .fixedSize()
            }

            HStack(
                alignment: VerticalAlignment.firstTextBaseline,
                spacing: Constants.titleSpacing
            ) {
                CategoryLine(category: content.category, detail: origin, lineLimit: nil)
                    .font(self.theme.fonts.subheadline)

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
        .clipShape(
            RoundedRectangle(
                cornerRadius: Constants.cornerRadius,
                style: RoundedCornerStyle.continuous
            )
        )
        .accessibilityElement(children: AccessibilityChildBehavior.combine)
    }
}

// MARK: - Константы

private extension DetailHeader {
    enum Constants {
        /// Расстояние между заголовком и временем
        static let titleSpacing: CGFloat = 8

        /// Расстояние между заголовком и подзаголовком
        static let subtitleSpacing: CGFloat = 2

        /// Отступ бейджей от подзаголовка
        static let badgesTopPadding: CGFloat = 7

        /// Радиус скругления карточки
        static let cornerRadius: CGFloat = 18

        /// Внутренние отступы карточки, слева с учётом полосы категории
        static let padding = EdgeInsets(
            top: 13,
            leading: 15 + CategoryLine.stripeWidth,
            bottom: 13,
            trailing: 15
        )
    }
}
#endif
