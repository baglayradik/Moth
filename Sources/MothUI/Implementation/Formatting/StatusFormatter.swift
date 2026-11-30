#if os(iOS)
import Foundation
import MothCore

/// Formatter of the network exchange status
struct StatusFormatter {
    /// Exchange status
    private let status: NetworkStatus

    /// Text language, nil means the app language
    private let locale: Locale?

    /// Creates a status formatter
    init(status: NetworkStatus, locale: Locale? = nil) {
        self.status = status
        self.locale = locale
    }

    /// Response code or description: `200`, `No response`, `Decoding failed`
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

// MARK: - Helpers

private extension StatusFormatter {
    /// String in the formatter's language
    func text(_ key: String) -> String {
        guard let locale = self.locale else {
            return Strings.text(key)
        }

        return Strings.text(key, locale: locale)
    }
}

// MARK: - Constants

private extension StatusFormatter {
    enum Constants {
        /// Key of the "No response" text
        static let noResponseKey = "network.noResponse"

        /// Key of the "Decoding failed" text
        static let decodingFailureKey = "network.decodingFailure"
    }
}
#endif
