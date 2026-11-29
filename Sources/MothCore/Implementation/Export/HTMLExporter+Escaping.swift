import Foundation

// MARK: - Экранирование

extension HTMLExporter {
    /// Экранирует текст для разметки, чтобы браузер не выполнил разметку из логов
    static func escaped(_ text: String) -> String {
        return Constants.htmlReplacements.reduce(text) { result, replacement in
            return result.replacingOccurrences(of: replacement.0, with: replacement.1)
        }
    }

    /// Заменяет в JSON символы <, > и & кодами, чтобы данные не закрыли блок script
    static func scriptSafeJSON(_ json: Data) -> Data {
        var result = Data()
        result.reserveCapacity(json.count)

        for byte in json {
            guard let replacement = Constants.scriptReplacements[byte] else {
                result.append(byte)

                continue
            }

            result.append(replacement)
        }

        return result
    }
}

// MARK: - Константы

private extension HTMLExporter {
    enum Constants {
        /// Замены спецсимволов HTML, амперсанд первым, чтобы не экранировать чужие сущности
        static let htmlReplacements = [
            ("&", "&amp;"),
            ("<", "&lt;"),
            (">", "&gt;"),
            ("\"", "&quot;"),
            ("'", "&#39;"),
        ]

        /// Замены байтов JSON внутри script, они встречаются только в строках и там допустимы
        static let scriptReplacements: [UInt8: Data] = [
            UInt8(ascii: "<"): Data("\\u003c".utf8),
            UInt8(ascii: ">"): Data("\\u003e".utf8),
            UInt8(ascii: "&"): Data("\\u0026".utf8),
        ]
    }
}
