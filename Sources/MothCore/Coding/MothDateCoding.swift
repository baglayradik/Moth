import Foundation

/// Запись и чтение дат строкой ISO 8601 с долями секунды, например 2023-11-14T22:13:20.123Z
enum MothDateCoding {
    /// Общий форматтер, ISO8601DateFormatter потокобезопасен по документации Apple
    nonisolated(unsafe) private static let formatter = {
        $0.formatOptions = Constants.formatOptions
        return $0
    }(ISO8601DateFormatter())

    /// Записывает дату строкой ISO 8601
    static func encode(_ date: Date, to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()

        try container.encode(MothDateCoding.formatter.string(from: date))
    }

    /// Читает дату из строки ISO 8601
    static func decode(from decoder: any Decoder) throws -> Date {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)

        guard let date = MothDateCoding.formatter.date(from: text) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: Constants.invalidDateMessage + text
            )
        }

        return date
    }
}

// MARK: - Константы

private extension MothDateCoding {
    enum Constants {
        /// Формат даты с часовым поясом и долями секунды
        static let formatOptions: ISO8601DateFormatter.Options = [
            .withInternetDateTime,
            .withFractionalSeconds,
        ]

        /// Начало сообщения об ошибке для строки, которая не читается как дата
        static let invalidDateMessage = "Invalid ISO 8601 date "
    }
}
