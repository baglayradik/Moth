import Foundation

/// Encodes and decodes dates as ISO 8601 with fractional seconds, like 2023-11-14T22:13:20.123Z
enum DateCoding {
    /// Shared formatter, ISO8601DateFormatter is thread-safe according to Apple docs
    nonisolated(unsafe) private static let formatter = {
        $0.formatOptions = Constants.formatOptions
        return $0
    }(ISO8601DateFormatter())

    /// Encodes a date as an ISO 8601 string
    static func encode(_ date: Date, to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()

        try container.encode(DateCoding.formatter.string(from: date))
    }

    /// Decodes a date from an ISO 8601 string
    static func decode(from decoder: any Decoder) throws -> Date {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)

        guard let date = DateCoding.formatter.date(from: text) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: Constants.invalidDateMessage + text
            )
        }

        return date
    }
}

// MARK: - Constants

private extension DateCoding {
    enum Constants {
        /// Date format with a time zone and fractional seconds
        static let formatOptions: ISO8601DateFormatter.Options = [
            .withInternetDateTime,
            .withFractionalSeconds,
        ]

        /// Error message prefix for a string that is not a valid date
        static let invalidDateMessage = "Invalid ISO 8601 date "
    }
}
