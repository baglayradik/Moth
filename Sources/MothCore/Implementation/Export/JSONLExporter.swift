import Foundation

/// Exports entries in the JSON Lines format
enum JSONLExporter {
    /// Encodes one entry per line, each line ends with a line break
    static func export(_ entries: [LogEntry]) -> Data {
        let encoder = JSONEncoder.moth()
        var data = Data()

        for entry in entries {
            // An entry that fails to encode is skipped, in-memory storage can hold one
            guard let line = try? encoder.encode(entry) else {
                continue
            }

            data.append(line)
            data.append(Constants.lineBreak)
        }

        return data
    }
}

// MARK: - Constants

private extension JSONLExporter {
    enum Constants {
        /// Line break after each entry
        static let lineBreak = Data("\n".utf8)
    }
}
