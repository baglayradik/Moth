import Foundation

extension JSONEncoder {
    /// Кодировщик с отсортированными ключами и датами ISO 8601 с долями секунды
    static func moth() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = Constants.outputFormatting
        encoder.dateEncodingStrategy = .custom(MothDateCoding.encode)

        return encoder
    }
}

extension JSONDecoder {
    /// Декодер, который читает даты ISO 8601 с долями секунды
    static func moth() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom(MothDateCoding.decode)

        return decoder
    }
}

// MARK: - Константы

private extension JSONEncoder {
    enum Constants {
        /// Ключи по алфавиту дают стабильный формат записи, а адреса остаются без экранирования
        static let outputFormatting: JSONEncoder.OutputFormatting = [
            .sortedKeys,
            .withoutEscapingSlashes,
        ]
    }
}
