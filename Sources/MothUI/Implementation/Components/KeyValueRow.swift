#if os(iOS)
import SwiftUI

/// Строка «ключ – значение»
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

        return HStack(alignment: VerticalAlignment.firstTextBaseline, spacing: Constants.gap) {
            Text(verbatim: self.key)
                .font(fonts.subheadline)
                .foregroundColor(self.theme.colors.secondaryText)
                .lineLimit(Constants.lineLimit)
                .layoutPriority(Constants.keyPriority)

            Spacer(minLength: Constants.gap)

            // Все значения одного размера, цифры одной ширины, чтобы время и числа не прыгали
            MaskedText(self.value)
                .font(fonts.subheadline.monospacedDigit())
                .foregroundColor(self.theme.colors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(EnabledTextSelectability.enabled)
        }
        .padding(.vertical, Constants.verticalPadding)
    }
}

// MARK: - Константы

private extension KeyValueRow {
    enum Constants {
        /// Вертикальный отступ строки
        static let verticalPadding: CGFloat = 9

        /// Минимальный зазор между ключом и значением
        static let gap: CGFloat = 12

        /// Ключ не сжимается раньше значения
        static let keyPriority: Double = 1

        /// Число строк ключа, значение переносится целиком
        static let lineLimit = 1
    }
}
#endif
