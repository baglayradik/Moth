#if os(iOS)
import MothCore
import SwiftUI

/// Model that exports the log to a file for sharing
@MainActor
final class ExportModel: ObservableObject {
    /// Export error
    enum ExportError: Error {
        /// No entries match the query
        case empty
    }

    /// Whether a file is being exported right now
    @Published private(set) var isPreparing = false

    /// Logger the log is exported from
    private let store: any LogStore

    /// Folder the file is written to
    private let directory: URL

    /// Current time source for the file name
    private let now: () -> Date

    /// Creates the model, writing the file to the temporary folder unless another one is given
    init(
        store: any LogStore,
        directory: URL = FileManager.default.temporaryDirectory,
        now: @escaping () -> Date = { return Date() }
    ) {
        self.store = store
        self.directory = directory
        self.now = now
    }

    /// Exports matching entries to a file and returns its URL, a nil query means the whole log
    func makeFile(format: LogExportFormat, query: LogQuery?) async throws -> URL {
        self.isPreparing = true
        defer { self.isPreparing = false }

        let query = query ?? LogQuery()

        guard try await self.store.count(matching: query) > .zero else {
            throw ExportError.empty
        }

        let data = try await self.store.export(format, matching: query)
        let url = self.directory.appendingPathComponent(self.fileName(for: format))

        try FileManager.default.createDirectory(
            at: self.directory,
            withIntermediateDirectories: true
        )
        try self.removeEarlierFiles()
        try data.write(to: url, options: Data.WritingOptions.atomic)

        return url
    }
}

// MARK: - Old files

private extension ExportModel {
    /// Removes exports of previous launches so they do not pile up in the folder
    func removeEarlierFiles() throws {
        let names = try FileManager.default.contentsOfDirectory(atPath: self.directory.path)

        for name in names where name.hasPrefix(Constants.prefix) {
            try FileManager.default.removeItem(at: self.directory.appendingPathComponent(name))
        }
    }
}

// MARK: - File name

private extension ExportModel {
    /// File name from the format and the current time
    func fileName(for format: LogExportFormat) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Constants.locale)
        formatter.dateFormat = Constants.dateFormat

        switch format {
        case .html:
            return Constants.prefix + formatter.string(from: self.now()) + Constants.htmlExtension

        case .jsonl:
            return Constants.prefix + formatter.string(from: self.now()) + Constants.jsonlExtension
        }
    }
}

// MARK: - Constants

private extension ExportModel {
    enum Constants {
        /// File name prefix
        static let prefix = "moth-logs-"

        /// HTML file extension
        static let htmlExtension = ".html"

        /// JSONL file extension
        static let jsonlExtension = ".jsonl"

        /// Formatter locale so digits do not depend on user settings
        static let locale = "en_US_POSIX"

        /// Date format in the file name
        static let dateFormat = "yyyy-MM-dd-HHmmss"
    }
}
#endif
