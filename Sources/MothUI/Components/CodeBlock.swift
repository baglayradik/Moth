#if os(iOS)
import SwiftUI

/// Моноширинный блок текста на подложке кода
struct CodeBlock: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Копируемый текст
    private let text: String

    /// Создаёт блок с заданным текстом
    init(_ text: String) {
        self.text = text
    }

    /// Содержимое блока
    var body: some View {
        return Text(verbatim: self.text)
            .font(self.theme.fonts.monospacedCaption)
            .foregroundColor(self.theme.colors.codeText)
            .textSelection(EnabledTextSelectability.enabled)
            .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
            .padding(Constants.padding)
            .background(self.theme.colors.codeBackground)
            .cornerRadius(Constants.cornerRadius)
    }
}

// MARK: - Константы

private extension CodeBlock {
    enum Constants {
        /// Внутренний отступ
        static let padding: CGFloat = 12

        /// Радиус скругления
        static let cornerRadius: CGFloat = 10
    }
}

// MARK: - Превью

#if DEBUG
struct CodeBlock_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            CodeBlock("{\n  \"status\": 200\n}")
                .padding()
                .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
