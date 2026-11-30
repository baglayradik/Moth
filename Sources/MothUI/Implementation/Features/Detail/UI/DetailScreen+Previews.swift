#if os(iOS) && DEBUG
import MothCore
import SwiftUI

/// Entry card previews
struct DetailScreen_Previews: PreviewProvider {
    /// Regular entry with a payload and one masked value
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

    /// Slow sign-in request with a masked header and a JSON body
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

// MARK: - Constants

private extension DetailScreen_Previews {
    enum Constants {
        /// Message of the regular entry
        static let message = "Card validation failed"

        /// Reason key in the metadata
        static let reasonKey = "reason"

        /// Reason in the metadata
        static let reasonValue = "expired"

        /// Phone key in the metadata
        static let phoneKey = "phone"

        /// Masked phone number
        static let phoneValue = "***67"

        /// Source file of the regular entry
        static let file = "Payments/PaymentService.swift"

        /// Source function of the regular entry
        static let function = "validate(card:)"

        /// Source line of the regular entry
        static let line = 88

        /// Source file of the request
        static let apiFile = "Network/AuthAPI.swift"

        /// Source function of the request
        static let apiFunction = "login()"

        /// Source line of the request
        static let apiLine = 42

        /// Request URL
        static let url = "https://api.example.com/api/v1/login"

        /// Request method
        static let method = "POST"

        /// Authorization header name
        static let authorizationName = "Authorization"

        /// Masked authorization value
        static let authorizationValue = "***et"

        /// Content type header name
        static let contentTypeName = "Content-Type"

        /// Content type
        static let contentTypeValue = "application/json"

        /// Request body with a masked password
        static let requestBody = "{\"login\": \"user\", \"password\": \"***r2\"}"

        /// Response body
        static let responseBody = "{\"id\": 1, \"name\": \"Ann\", \"ttl\": 3600}"

        /// Response status code
        static let statusCode = 200

        /// Exchange duration, more than three times the threshold
        static let duration: TimeInterval = 3.4

        /// Slow request threshold
        static let slowThreshold: TimeInterval = 1
    }
}
#endif
