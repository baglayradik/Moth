#if os(iOS)
import SwiftUI
import UIKit

/// Строка «ключ – значение»: ключ мелко сверху, значение моноширинным на всю ширину
struct KeyValueRow: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Название значения
    let key: String

    /// Значение, замаскированные части показаны с замком
    let value: String

    /// Содержимое строки
    var body: some View {
        let fonts = self.theme.fonts

        return VStack(alignment: HorizontalAlignment.leading, spacing: Constants.keySpacing) {
            Text(verbatim: self.key)
                .font(fonts.caption)
                .foregroundColor(self.theme.colors.secondaryText)

            // Перенос в любом месте: длинные идентификаторы и токены не рвутся дефисами по слогам
            MaskedText(self.value, breaksAnywhere: true)
                .font(fonts.monospacedCaption)
                .foregroundColor(self.theme.colors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
        .padding(.vertical, Constants.verticalPadding)
        .contentShape(Rectangle())
        // Выделение скопировало бы невидимые разрывы переноса, поэтому копируется исходное значение
        .contextMenu {
            Button(Strings.text(Constants.copyKey)) {
                UIPasteboard.general.string = self.value
            }
        }
    }
}

// MARK: - Константы

private extension KeyValueRow {
    enum Constants {
        /// Вертикальный отступ строки
        static let verticalPadding: CGFloat = 8

        /// Расстояние между ключом и значением
        static let keySpacing: CGFloat = 3

        /// Ключ пункта «Скопировать»
        static let copyKey = "codeBlock.copy"
    }
}
#endif
