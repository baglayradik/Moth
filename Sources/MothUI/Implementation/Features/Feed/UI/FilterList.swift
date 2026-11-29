#if os(iOS)
import SwiftUI

// MARK: - Список

/// Подпись «N записей в выборке» и карточка строк с разделителями после галочки
struct FilterList<Row: View>: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Счётчики строк, nil – сводка ещё не загружена
    let counts: [Int?]

    /// Строка по номеру
    @ViewBuilder let row: (Int) -> Row

    /// Подпись и карточка
    var body: some View {
        let total = self.counts.compactMap { count in return count }.reduce(Int.zero, +)
        let isLoaded = self.counts.contains { count in return count != nil }

        return VStack(
            alignment: HorizontalAlignment.leading,
            spacing: FilterListConstants.spacing
        ) {
            // До сводки подпись прозрачна, но место держит, чтобы список не прыгал
            Text(verbatim: FeedText.filterTotal(total))
                .font(self.theme.fonts.caption)
                .foregroundColor(self.theme.colors.secondaryText)
                .padding(.horizontal, FilterListConstants.captionInset)
                .opacity(isLoaded ? FilterListConstants.visible : .zero)

            VStack(alignment: HorizontalAlignment.leading, spacing: .zero) {
                ForEach(self.counts.indices, id: \.self) { index in
                    if index > .zero {
                        Divider()
                            .padding(.leading, FilterRowConstants.separatorInset)
                    }

                    self.row(index)
                }
            }
            .background(self.theme.colors.surface)
            .cornerRadius(FilterListConstants.cornerRadius)
        }
    }
}

// MARK: - Строка

/// Строка шторки фильтра: круглая галочка, название и счётчик, полоса доли записей
struct FilterRow<Title: View>: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Название для VoiceOver
    let label: String

    /// Счётчик, nil – сводка ещё не загружена, без числа и с пустой полосой
    let count: Int?

    /// Наибольший счётчик среди строк, к нему считается доля
    let maxCount: Int?

    /// Цвет строки: галочки и полосы
    let color: Color

    /// Выбрана ли строка
    let isSelected: Bool

    /// Действие по нажатию
    let action: () -> Void

    /// Название строки
    @ViewBuilder let title: () -> Title

    /// Содержимое строки
    var body: some View {
        let countText = self.count.map { count in return count.formatted() }
        let spoken = [self.label, countText].compactMap { part in return part }
            .joined(separator: FilterRowConstants.spokenSeparator)

        return Button(action: self.action) {
            HStack(spacing: FilterRowConstants.spacing) {
                self.check

                VStack(
                    alignment: HorizontalAlignment.leading,
                    spacing: FilterRowConstants.trackSpacing
                ) {
                    HStack(alignment: VerticalAlignment.firstTextBaseline) {
                        self.title()

                        Spacer(minLength: FilterRowConstants.spacing)

                        Text(verbatim: countText ?? String())
                            .font(self.theme.fonts.subheadline.monospacedDigit())
                            .foregroundColor(self.theme.colors.secondaryText)
                    }

                    self.track
                }
            }
            .padding(FilterRowConstants.padding)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityElement(children: AccessibilityChildBehavior.ignore)
        .accessibilityLabel(Text(verbatim: spoken))
        .accessibilityAddTraits(
            self.isSelected ? [AccessibilityTraits.isButton, AccessibilityTraits.isSelected]
                : AccessibilityTraits.isButton
        )
    }
}

private extension FilterRow {
    /// Круглая галочка: залита цветом строки или тонкое кольцо
    @ViewBuilder var check: some View {
        let side = FilterRowConstants.checkSide

        if self.isSelected {
            Image(systemName: FilterRowConstants.checkmarkIcon)
                .font(self.theme.fonts.caption.weight(Font.Weight.bold))
                .foregroundColor(Color.white)
                .frame(width: side, height: side)
                .background(self.color, in: Circle())
        } else {
            Circle()
                .strokeBorder(
                    self.theme.colors.secondaryText.opacity(FilterRowConstants.ringOpacity),
                    lineWidth: FilterRowConstants.ringWidth
                )
                .frame(width: side, height: side)
        }
    }

    /// Дорожка с полосой доли записей, полоса растёт при появлении счётчиков
    var track: some View {
        return GeometryReader { proxy in
            ZStack(alignment: Alignment.leading) {
                Capsule()
                    .fill(self.theme.colors.separator)

                Capsule()
                    .fill(self.color)
                    .frame(width: proxy.size.width * self.share)
            }
        }
        .frame(height: FilterRowConstants.trackHeight)
        .animation(
            Animation.easeOut(duration: FilterRowConstants.trackAnimationDuration),
            value: self.share
        )
    }

    /// Доля записей строки от наибольшей, не меньше минимальной, без записей или счётчиков – ноль
    var share: CGFloat {
        guard let count = self.count, count > .zero, let maxCount = self.maxCount else {
            return .zero
        }

        return max(CGFloat(count) / CGFloat(maxCount), FilterRowConstants.minimumShare)
    }
}

// MARK: - Константы

/// Константы списка шторки фильтра, у обобщённого типа своих статических свойств быть не может
private enum FilterListConstants {
    /// Расстояние между подписью и карточкой
    static let spacing: CGFloat = 8

    /// Отступ подписи от краёв карточки
    static let captionInset: CGFloat = 4

    /// Непрозрачность видимой подписи
    static let visible: Double = 1

    /// Скругление карточки строк
    static let cornerRadius: CGFloat = 18
}

/// Константы строки шторки фильтра, у обобщённого типа своих статических свойств быть не может
private enum FilterRowConstants {
    /// Символ галочки выбранной строки
    static let checkmarkIcon = "checkmark"

    /// Разделитель названия и счётчика для VoiceOver
    static let spokenSeparator = ", "

    /// Сторона круглой галочки
    static let checkSide: CGFloat = 22

    /// Толщина кольца невыбранной галочки
    static let ringWidth: CGFloat = 1.5

    /// Прозрачность кольца невыбранной галочки от вторичного текста
    static let ringOpacity = 0.5

    /// Расстояние между галочкой, текстом и счётчиком
    static let spacing: CGFloat = 12

    /// Расстояние между строкой текста и полосой
    static let trackSpacing: CGFloat = 6

    /// Высота дорожки полосы
    static let trackHeight: CGFloat = 5

    /// Длительность роста полосы в секундах
    static let trackAnimationDuration = 0.3

    /// Наименьшая доля полосы, чтобы цвет строки был виден и у малых счётчиков
    static let minimumShare: CGFloat = 0.03

    /// Отступы строки
    static let padding = EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)

    /// Отступ разделителя слева – за галочкой
    static let separatorInset: CGFloat = 48
}
#endif
