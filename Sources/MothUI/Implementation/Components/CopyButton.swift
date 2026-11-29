#if os(iOS)
import SwiftUI
import UIKit

/// Кнопка «Скопировать», которая на время показывает «Скопировано»
struct CopyButton: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Показан ли отклик о копировании
    @State private var isCopied = false

    /// Текст для копирования, собирается только по нажатию
    private let text: () -> String

    /// Создаёт кнопку, текст для копирования собирается по нажатию
    init(text: @escaping () -> String) {
        self.text = text
    }

    /// Подпись кнопки
    var body: some View {
        return Button(action: self.copy) {
            Text(verbatim: Strings.text(self.isCopied ? Constants.copiedKey : Constants.copyKey))
                .font(self.theme.fonts.caption)
        }
    }
}

// MARK: - Помощники

private extension CopyButton {
    /// Копирует текст в буфер обмена и на время показывает отклик
    func copy() {
        UIPasteboard.general.string = self.text()
        self.isCopied = true

        DispatchQueue.main.asyncAfter(deadline: DispatchTime.now() + Constants.feedbackDuration) {
            self.isCopied = false
        }
    }
}

// MARK: - Константы

private extension CopyButton {
    enum Constants {
        /// Ключ подписи кнопки копирования
        static let copyKey = "codeBlock.copy"

        /// Ключ подписи отклика о копировании
        static let copiedKey = "codeBlock.copied"

        /// Сколько секунд показывается отклик
        static let feedbackDuration = 1.5
    }
}
#endif
