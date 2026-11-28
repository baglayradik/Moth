import Foundation

/// Выгружает записи в формат JSON Lines
enum JSONLExporter {
    /// Кодирует записи по одной на строку, каждая строка заканчивается переводом строки
    static func export(_ entries: [LogEntry]) -> Data {
        let encoder = JSONEncoder.moth()
        var data = Data()

        for entry in entries {
            // Запись, которую не удалось закодировать, пропускается, в памяти такая возможна
            guard let line = try? encoder.encode(entry) else {
                continue
            }

            data.append(line)
            data.append(Constants.lineBreak)
        }

        return data
    }
}

// MARK: - Константы

private extension JSONLExporter {
    enum Constants {
        /// Перевод строки после каждой записи
        static let lineBreak = Data("\n".utf8)
    }
}
