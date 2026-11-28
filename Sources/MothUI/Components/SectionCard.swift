#if os(iOS)
import SwiftUI

/// Карточка с мелким серым заголовком, кнопкой копирования справа от него и содержимым
struct SectionCard<Content: View>: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Локализованный заголовок
    private let title: String

    /// Текст для «Скопировать» в строке заголовка, nil – кнопки нет
    private let copyText: (() -> String)?

    /// Содержимое карточки
    private let content: Content

    /// Создаёт карточку с заголовком, содержимым и, если задан текст, кнопкой копирования
    init(
        title: String,
        copyText: (() -> String)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.copyText = copyText
        self.content = content()
    }

    /// Содержимое карточки
    var body: some View {
        return VStack(alignment: HorizontalAlignment.leading, spacing: CGFloat.zero) {
            HStack(alignment: VerticalAlignment.firstTextBaseline) {
                Text(verbatim: self.title)
                    .font(self.theme.fonts.caption.weight(Font.Weight.semibold))
                    .foregroundColor(self.theme.colors.secondaryText)

                if let copyText = self.copyText {
                    Spacer()

                    CopyButton(text: copyText)
                }
            }
            .padding(Constants.titlePadding)

            self.content
                .padding(.horizontal, Constants.horizontalPadding)
                .padding(.bottom, Constants.bottomPadding)
        }
        .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
        .background(self.theme.colors.surface)
        .clipShape(
            RoundedRectangle(
                cornerRadius: Constants.cornerRadius,
                style: RoundedCornerStyle.continuous
            )
        )
    }
}

// MARK: - Константы

private extension SectionCard {
    enum Constants {
        /// Отступы заголовка карточки
        static var titlePadding: EdgeInsets {
            return EdgeInsets(top: 12, leading: 15, bottom: 4, trailing: 15)
        }

        /// Горизонтальный отступ содержимого
        static var horizontalPadding: CGFloat { return 15 }

        /// Нижний отступ содержимого
        static var bottomPadding: CGFloat { return 12 }

        /// Радиус скругления
        static var cornerRadius: CGFloat { return 18 }
    }
}

// MARK: - Превью

#if DEBUG
struct SectionCard_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            SectionCard(title: "Headers") {
                SectionRows(
                    items: [["Authorization", "***et"], ["Accept", "application/json"]]
                ) { pair in
                    KeyValueRow(key: pair[0], value: pair[1])
                }
            }
            .padding()
            .background(MothTheme.Colors.system.background)
            .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
