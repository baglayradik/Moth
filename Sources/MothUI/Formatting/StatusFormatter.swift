#if os(iOS)
import Foundation
import MothCore

/// Форматтер статуса сетевого обмена
struct StatusFormatter {
    /// Статус обмена
    private let status: NetworkStatus

    /// Язык текста, nil – язык приложения
    private let locale: Locale?

    /// Создаёт форматтер статуса
    init(status: NetworkStatus, locale: Locale? = nil) {
        self.status = status
        self.locale = locale
    }

    /// Код ответа или описание: `200`, `Нет ответа`, `Ошибка разбора`
    var title: String {
        switch self.status {
        case let .success(code),
             let .warning(code),
             let .serverError(code):
            return String(code)

        case .noResponse:
            return self.text(Constants.noResponseKey)

        case .decodingFailure:
            return self.text(Constants.decodingFailureKey)
        }
    }
}

// MARK: - Помощники

private extension StatusFormatter {
    /// Строка на языке форматтера
    func text(_ key: String) -> String {
        guard let locale = self.locale else {
            return Strings.text(key)
        }

        return Strings.text(key, locale: locale)
    }
}

// MARK: - Константы

private extension StatusFormatter {
    enum Constants {
        /// Ключ текста «Нет ответа»
        static let noResponseKey = "network.noResponse"

        /// Ключ текста «Ошибка разбора»
        static let decodingFailureKey = "network.decodingFailure"
    }
}
#endif
