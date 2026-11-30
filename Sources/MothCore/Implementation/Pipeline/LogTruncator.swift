import Foundation

/// Truncates oversized text fields of an entry before storing
struct LogTruncator: Sendable {
    /// Maximum size of one text field in UTF-8 bytes
    private let maxTextSize: Int

    init(maxTextSize: Int) {
        self.maxTextSize = maxTextSize
    }

    /// Returns a copy of the entry with truncated texts, keys are unchanged
    func truncated(_ entry: LogEntry) -> LogEntry {
        var entry = entry
        entry.message = self.truncatedText(entry.message)
        entry.payload = entry.payload.map { payload in
            return AnyLogPayload(kind: payload.kind, value: self.truncatedPayload(payload.value))
        }

        return entry
    }
}

// MARK: - Truncation

private extension LogTruncator {
    /// Checks that the text is over the limit
    func isOversized(_ text: String) -> Bool {
        return text.utf8.count > self.maxTextSize
    }

    /// Recursively truncates payload strings
    func truncatedPayload(_ value: LogValue) -> LogValue {
        switch value {
        case let .string(text):
            return .string(self.truncatedText(text))

        case let .array(values):
            return .array(values.map(self.truncatedPayload))

        case let .object(values):
            return .object(values.mapValues(self.truncatedPayload))

        case .null, .bool, .int, .double:
            return value
        }
    }

    /// Truncates long values of JSON text one by one, other text by its start
    func truncatedText(_ text: String) -> String {
        guard self.isOversized(text) else {
            return text
        }

        return self.truncatedJSON(text) ?? self.truncatedPlainText(text)
    }

    /// JSON text with each long string value truncated so it stays valid, nil for other text
    func truncatedJSON(_ text: String) -> String? {
        guard
            let start = text.first(where: { character in return character.isWhitespace == false }),
            Constants.jsonStarts.contains(start),
            let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)),
            let data = try? JSONSerialization.data(
                withJSONObject: self.truncatedJSONValue(object),
                options: Constants.jsonWritingOptions
            )
        else {
            return nil
        }

        return String(decoding: data, as: UTF8.self)
    }

    /// Recursively truncates string values of a parsed JSON object
    func truncatedJSONValue(_ value: Any) -> Any {
        switch value {
        case let text as String:
            return self.truncatedPlainText(text)

        case let array as [Any]:
            return array.map(self.truncatedJSONValue)

        case let object as [String: Any]:
            return object.mapValues(self.truncatedJSONValue)

        default:
            return value
        }
    }

    /// Keeps the text start within the limit by whole characters and appends the dropped size
    func truncatedPlainText(_ text: String) -> String {
        guard self.isOversized(text) else {
            return text
        }

        var keptSize = 0
        var end = text.startIndex

        for index in text.indices {
            let characterSize = text[index].utf8.count

            guard keptSize + characterSize <= self.maxTextSize else {
                break
            }

            keptSize += characterSize
            end = text.index(after: index)
        }

        let droppedSize = text.utf8.count - keptSize

        return String(text[..<end]) + String(format: Constants.truncationMarkFormat, droppedSize)
    }
}

// MARK: - Constants

private extension LogTruncator {
    enum Constants {
        /// Mark at the end of truncated text with the number of dropped bytes
        static let truncationMarkFormat = "… [truncated %d bytes]"

        /// First characters of a JSON object or array
        static let jsonStarts: Set<Character> = ["{", "["]

        /// Same output format as masked bodies: sorted keys, slashes kept
        static let jsonWritingOptions: JSONSerialization.WritingOptions = [
            .sortedKeys,
            .withoutEscapingSlashes,
        ]
    }
}
