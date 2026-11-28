#if os(iOS)
import SwiftUI

/// Бейдж с текстом цветом на подложке того же цвета
struct Badge: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Текст бейджа
    private let text: String

    /// Цвет текста и подложки, серый если нет
    private let color: Color?

    /// Набирается ли текст моноширинным шрифтом
    private let monospaced: Bool

    /// Создаёт бейдж с заданным текстом и цветом
    init(_ text: String, color: Color?, monospaced: Bool = false) {
        self.text = text
        self.color = color
        self.monospaced = monospaced
    }

    /// Содержимое бейджа
    var body: some View {
        let tint = self.color ?? self.theme.colors.secondaryText
        let font = self.monospaced ? self.theme.fonts.monospacedCaption : self.theme.fonts.caption

        return Text(self.text)
            .font(font.weight(Font.Weight.bold))
            .foregroundColor(tint)
            .lineLimit(Constants.lineLimit)
            .padding(.horizontal, Constants.horizontalPadding)
            .frame(minHeight: Constants.minHeight)
            .background(tint.opacity(Constants.backgroundOpacity))
            .cornerRadius(Constants.cornerRadius)
    }
}

// MARK: - Константы

private extension Badge {
    enum Constants {
        /// Число строк текста
        static let lineLimit = 1

        /// Горизонтальный отступ
        static let horizontalPadding = 7.0

        /// Минимальная высота
        static let minHeight = 20.0

        /// Радиус скругления
        static let cornerRadius = 6.0

        /// Прозрачность подложки
        static let backgroundOpacity = 0.15
    }
}

// MARK: - Превью

#if DEBUG
struct Badge_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            HStack {
                Badge("200", color: MothTheme.Colors.system.success)
                Badge("404", color: MothTheme.Colors.LevelColors.system.warning)
                Badge("GET", color: nil, monospaced: true)
                Badge("Инфо", color: nil)
            }
            .padding()
            .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
