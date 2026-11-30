import Foundation

extension JSONEncoder {
    /// Encoder with sorted keys and ISO 8601 dates with fractional seconds
    static func moth() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = Constants.outputFormatting
        encoder.dateEncodingStrategy = .custom(DateCoding.encode)

        return encoder
    }
}

extension JSONDecoder {
    /// Decoder that reads ISO 8601 dates with fractional seconds
    static func moth() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom(DateCoding.decode)

        return decoder
    }
}

// MARK: - Constants

private extension JSONEncoder {
    enum Constants {
        /// Sorted keys keep the stored format stable and URLs stay unescaped
        static let outputFormatting: JSONEncoder.OutputFormatting = [
            .sortedKeys,
            .withoutEscapingSlashes,
        ]
    }
}
