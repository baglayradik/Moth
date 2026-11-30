#if os(iOS)
import Foundation
import Testing
@testable import MothCore
@testable import MothUI

/// Export model tests on a temporary folder
@MainActor
final class ExportModelTests {
    /// UserDefaults suite name, unique per test
    private let suite = "\(Fixtures.Constants.suitePrefix)\(UUID())"

    /// Test temporary folder
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: self.suite)
        try? FileManager.default.removeItem(at: self.directory)
    }

    /// HTML file lies in the folder and is named by date
    @Test("Export to HTML → file with the date in its name and markup inside")
    func shareWritesHTMLFileWithDatedName() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        Fixtures.log(2, into: moth)

        let url = try await model.makeFile(format: LogExportFormat.html, query: nil)

        let text = try String(contentsOf: url, encoding: String.Encoding.utf8)
        #expect(url.lastPathComponent == "moth-logs-2026-11-27-093005.html")
        #expect(url.deletingLastPathComponent().standardizedFileURL
            == self.directory.standardizedFileURL)
        #expect(text.contains("<html"))
    }

    /// Repeated export does not pile up files in the folder
    @Test("Two exports in a row → exactly one file in the folder")
    func sharingTwiceLeavesOneFile() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)

        _ = try await model.makeFile(format: LogExportFormat.html, query: nil)
        _ = try await model.makeFile(format: LogExportFormat.jsonl, query: nil)

        let names = try FileManager.default.contentsOfDirectory(atPath: self.directory.path)
        #expect(names.count == 1)
        #expect(names.first?.hasSuffix(".jsonl") == true)
    }

    /// JSONL with a filter has only matching entries
    @Test("Export to JSONL with a filter → only the category's entries in the file")
    func shareWithFiltersExportsOnlyMatchingEntries() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        moth.info("push-one", category: LogCategory.push)
        moth.info("net-one", category: LogCategory.network)

        let url = try await model.makeFile(
            format: LogExportFormat.jsonl,
            query: LogQuery(categories: [LogCategory.push])
        )

        let text = try String(contentsOf: url, encoding: String.Encoding.utf8)
        #expect(url.pathExtension == "jsonl")
        #expect(text.contains("push-one"))
        #expect(text.contains("net-one") == false)
    }

    /// Empty selection throws an error instead of giving an empty file
    @Test("Export with a filter matching no entries → empty error, no file")
    func sharingEmptySelectionThrowsEmpty() async throws {
        let moth = Fixtures.makeMoth(suite: self.suite)
        let model = self.makeModel(moth: moth)
        moth.info("net-one", category: LogCategory.network)

        await #expect(throws: ExportModel.ExportError.empty) {
            _ = try await model.makeFile(
                format: LogExportFormat.html,
                query: LogQuery(categories: [LogCategory.push])
            )
        }

        #expect(FileManager.default.fileExists(atPath: self.directory.path) == false)
        #expect(model.isPreparing == false)
    }
}

// MARK: - Helpers

private extension ExportModelTests {
    /// Model with time fixed at 2026-11-27 09:30:05 in the local calendar
    func makeModel(moth: Moth) -> ExportModel {
        let date = Calendar.current.date(
            from: DateComponents(year: 2026, month: 11, day: 27, hour: 9, minute: 30, second: 5)
        ) ?? Date()

        return ExportModel(store: moth, directory: self.directory, now: { return date })
    }
}
#endif
