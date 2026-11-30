import Foundation

/// Truncates oversized text fields of an entry before storing
struct LogTruncator: Sendable {
    /// Maximum size of one text field in UTF-8 bytes
    private let maxTextSize: Int

    init(maxTextSize: Int) {
        self.maxTextSize = maxTextSize
    }

    /// Checks whether the entry has text over the limit
    func isOversized(_ entry: LogEntry) -> Bool {
        return self.texts(of: entry).contains { return self.isOversized($0) }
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
    /// All entry texts checked for size
    func texts(of entry: LogEntry) -> [String] {
        let payloadTexts = entry.payload?.value.stringLeaves ?? []

        return [entry.message] + payloadTexts
    }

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

    /// Keeps the text start within the limit by whole characters and appends the dropped size
    func truncatedText(_ text: String) -> String {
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
    }
}
