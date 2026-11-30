import Foundation

// MARK: - Escaping

extension HTMLExporter {
    /// Escapes text for markup so the browser does not run markup from the logs
    static func escaped(_ text: String) -> String {
        return Constants.htmlReplacements.reduce(text) { result, replacement in
            return result.replacingOccurrences(of: replacement.0, with: replacement.1)
        }
    }

    /// Replaces <, > and & in JSON with codes so the data cannot close the script block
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

// MARK: - Constants

private extension HTMLExporter {
    enum Constants {
        /// HTML special character replacements, ampersand first so new entities stay intact
        static let htmlReplacements = [
            ("&", "&amp;"),
            ("<", "&lt;"),
            (">", "&gt;"),
            ("\"", "&quot;"),
            ("'", "&#39;"),
        ]

        /// JSON byte replacements inside script, the bytes occur only in strings where escapes work
        static let scriptReplacements: [UInt8: Data] = [
            UInt8(ascii: "<"): Data("\\u003c".utf8),
            UInt8(ascii: ">"): Data("\\u003e".utf8),
            UInt8(ascii: "&"): Data("\\u0026".utf8),
        ]
    }
}
