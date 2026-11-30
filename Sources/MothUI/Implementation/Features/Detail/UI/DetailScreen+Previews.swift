#if os(iOS) && DEBUG
import MothCore
import SwiftUI

/// Превью карточки
struct DetailScreen_Previews: PreviewProvider {
    /// Обычная запись с нагрузкой, одно значение замаскировано
    private static let plain = LogEntry(
        launchID: UUID(),
        level: LogLevel.error,
        category: LogCategory.general,
        message: Constants.message,
        source: LogSource(file: Constants.file, function: Constants.function, line: Constants.line),
        payload: AnyLogPayload(LogValue.object([
            Constants.reasonKey: LogValue.string(Constants.reasonValue),
            Constants.phoneKey: LogValue.string(Constants.phoneValue),
        ]))
    )

    /// Медленный запрос входа с замаскированным заголовком и JSON-телом
    private static let network = LogEntry(
        launchID: UUID(),
        level: LogLevel.info,
        category: LogCategory.network,
        message: Constants.url,
        source: LogSource(
            file: Constants.apiFile,
            function: Constants.apiFunction,
            line: Constants.apiLine
        ),
        payload: AnyLogPayload(
            NetworkRecord(
                request: NetworkRecord.Request(
                    url: Constants.url,
                    method: Constants.method,
                    headers: [
                        Constants.authorizationName: Constants.authorizationValue,
                        Constants.contentTypeName: Constants.contentTypeValue,
                    ],
                    body: Constants.requestBody
                ),
                response: NetworkRecord.Response(
                    statusCode: Constants.statusCode,
                    headers: [Constants.contentTypeName: Constants.contentTypeValue],
                    body: Constants.responseBody,
                    decodingError: nil
                ),
                failure: nil,
                duration: Constants.duration,
                serializationDuration: nil
            )
        )
    )

    static var previews: some View {
        return ForEach(MothTheme.previewVariants, id: \.name) { variant in
            ForEach([DetailScreen_Previews.network, DetailScreen_Previews.plain]) { entry in
                NavigationView {
                    DetailScreen(
                        entry: entry,
                        launch: nil,
                        slowThreshold: Constants.slowThreshold
                    )
                }
                .mothTheme(variant.theme)
                .preferredColorScheme(variant.scheme)
                .previewDisplayName(variant.name)
            }
        }
    }
}

// MARK: - Константы

private extension DetailScreen_Previews {
    enum Constants {
        /// Сообщение обычной записи
        static let message = "Card validation failed"

        /// Ключ причины в метаданных
        static let reasonKey = "reason"

        /// Причина в метаданных
        static let reasonValue = "expired"

        /// Ключ телефона в метаданных
        static let phoneKey = "phone"

        /// Замаскированный телефон
        static let phoneValue = "***67"

        /// Файл источника обычной записи
        static let file = "Payments/PaymentService.swift"

        /// Функция источника обычной записи
        static let function = "validate(card:)"

        /// Строка источника обычной записи
        static let line = 88

        /// Файл источника запроса
        static let apiFile = "Network/AuthAPI.swift"

        /// Функция источника запроса
        static let apiFunction = "login()"

        /// Строка источника запроса
        static let apiLine = 42

        /// Адрес запроса
        static let url = "https://api.example.com/api/v1/login"

        /// Метод запроса
        static let method = "POST"

        /// Имя заголовка авторизации
        static let authorizationName = "Authorization"

        /// Замаскированное значение авторизации
        static let authorizationValue = "***et"

        /// Имя заголовка типа содержимого
        static let contentTypeName = "Content-Type"

        /// Тип содержимого
        static let contentTypeValue = "application/json"

        /// Тело запроса с замаскированным паролем
        static let requestBody = "{\"login\": \"user\", \"password\": \"***r2\"}"

        /// Тело ответа
        static let responseBody = "{\"id\": 1, \"name\": \"Ann\", \"ttl\": 3600}"

        /// Код ответа
        static let statusCode = 200

        /// Длительность обмена, больше трёх порогов
        static let duration: TimeInterval = 3.4

        /// Порог медленного запроса
        static let slowThreshold: TimeInterval = 1
    }
}
#endif
