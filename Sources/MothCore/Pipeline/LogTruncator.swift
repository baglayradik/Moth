import Foundation

/// Обрезает слишком большие текстовые поля записи перед сохранением
struct LogTruncator: Sendable {
    /// Наибольший размер одного текстового поля в байтах UTF-8
    private let maxFieldSize: Int

    init(maxFieldSize: Int) {
        self.maxFieldSize = maxFieldSize
    }

    /// Проверяет, есть ли в записи текст больше лимита
    func isOversized(_ entry: LogEntry) -> Bool {
        return self.texts(of: entry).contains { return self.isOversized($0) }
    }

    /// Возвращает копию записи с обрезанными текстами, ключи не меняются
    func truncated(_ entry: LogEntry) -> LogEntry {
        var entry = entry
        entry.message = self.truncatedText(entry.message)
        entry.metadata = entry.metadata.mapValues(self.truncatedText)
        entry.payload = entry.payload.map { payload in
            return AnyLogPayload(kind: payload.kind, value: self.truncatedPayload(payload.value))
        }

        return entry
    }
}

// MARK: - Обрезка

private extension LogTruncator {
    /// Все тексты записи, которые проверяются на размер
    func texts(of entry: LogEntry) -> [String] {
        let payloadTexts = entry.payload?.value.stringLeaves ?? []

        return [entry.message] + entry.metadata.values + payloadTexts
    }

    /// Проверяет, что текст больше лимита
    func isOversized(_ text: String) -> Bool {
        return text.utf8.count > self.maxFieldSize
    }

    /// Рекурсивно обрезает строки полезной нагрузки
    func truncatedPayload(_ value: JSONValue) -> JSONValue {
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

    /// Оставляет начало текста в пределах лимита по целым символам и дописывает, сколько отброшено
    func truncatedText(_ text: String) -> String {
        guard self.isOversized(text) else {
            return text
        }

        var keptSize = 0
        var end = text.startIndex

        for index in text.indices {
            let characterSize = text[index].utf8.count

            guard keptSize + characterSize <= self.maxFieldSize else {
                break
            }

            keptSize += characterSize
            end = text.index(after: index)
        }

        let droppedSize = text.utf8.count - keptSize

        return String(text[..<end]) + String(format: Constants.truncationMarkFormat, droppedSize)
    }
}

// MARK: - Константы

private extension LogTruncator {
    enum Constants {
        /// Пометка в конце обрезанного текста с числом отброшенных байт
        static let truncationMarkFormat = "… [truncated %d bytes]"
    }
}
