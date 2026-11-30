import Foundation
import Testing
@testable import MothCore

final class JSONLExporterTests: Sendable {
    /// Имя набора UserDefaults, уникальное для каждого теста
    private let suite = "\(Constants.suitePrefix)\(UUID())"

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: self.suite)
    }

    @Test("JSONL has one decodable line per entry")
    func jsonlHasOneDecodableLinePerEntry() throws {
        let entries = (0..<3).map { index in
            return Fixtures.entry(message: "Message \(index)")
        }

        let data = JSONLExporter.export(entries)
        let text = String(decoding: data, as: UTF8.self)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)

        #expect(text.hasSuffix("\n"))
        #expect(lines.count == 4)

        let decoded = try lines.dropLast().map { line in
            return try JSONDecoder.moth().decode(LogEntry.self, from: Data(line.utf8))
        }

        #expect(decoded == entries)
    }

    @Test("Export of no matching entries is empty data for both formats")
    func exportOfNoMatchingEntriesIsEmptyDataForBothFormats() async throws {
        let moth = self.makeMoth()
        let query = LogQuery(categories: [Constants.missing])

        #expect(try await moth.export(.jsonl, matching: query).isEmpty)
        #expect(try await moth.export(.html, matching: query).isEmpty)
    }

    @Test("Export is masked when entries are stored unmasked")
    func exportIsMaskedWhenEntriesAreStoredUnmasked() async throws {
        let masking = Moth.Masking(keys: ["phone"], storesUnmasked: true)
        let moth = self.makeMoth(masking: masking)

        moth.info("Call", payload: Fixtures.phonePayload(Fixtures.Constants.phone))

        let stored = try await moth.entries(matching: LogQuery(text: "Call"))
        let json = String(decoding: try await moth.export(.jsonl), as: UTF8.self)

        #expect(stored.first?.payload?.value == Fixtures.phonePayload(Fixtures.Constants.phone))
        #expect(json.contains("\"phone\":\"\(Fixtures.Constants.maskedPhone)\""))
        #expect(json.contains(Fixtures.Constants.phone) == false)
    }

    @Test("Export masks rows stored raw under an earlier configuration")
    func exportMasksRowsStoredRawEarlier() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let raw = Moth.Masking(keys: ["phone"], storesUnmasked: true)
        let first = self.makeSQLiteMoth(directory: directory, masking: raw)
        first.info("Call", payload: Fixtures.phonePayload(Fixtures.Constants.phone))
        _ = try await first.entries()

        let second = self.makeSQLiteMoth(
            directory: directory,
            masking: Moth.Masking(keys: ["phone"])
        )
        let json = String(decoding: try await second.export(.jsonl), as: UTF8.self)

        #expect(json.contains("\"phone\":\"\(Fixtures.Constants.maskedPhone)\""))
        #expect(json.contains(Fixtures.Constants.phone) == false)
    }

    @Test("JSONL keeps embedded newline on one line")
    func jsonlKeepsEmbeddedNewlineOnOneLine() throws {
        let data = JSONLExporter.export([Fixtures.entry(message: "a\nb")])
        let lines = String(decoding: data, as: UTF8.self).split(separator: "\n")

        #expect(lines.count == 1)

        let decoded = try JSONDecoder.moth().decode(LogEntry.self, from: Data(lines[0].utf8))

        #expect(decoded.message == "a\nb")
    }

    @Test("Export respects query and goes from oldest to newest")
    func exportRespectsQueryAndGoesFromOldestToNewest() async throws {
        let moth = self.makeMoth()

        moth.info("First", category: Constants.payments)
        moth.info("Other")
        moth.info("Second", category: Constants.payments)

        let query = LogQuery(categories: [Constants.payments], order: .newestFirst, limit: 1)
        let data = try await moth.export(.jsonl, matching: query)
        let messages = try String(decoding: data, as: UTF8.self)
            .split(separator: "\n")
            .map { line in
                return try JSONDecoder.moth().decode(LogEntry.self, from: Data(line.utf8)).message
            }

        #expect(messages == ["First", "Second"])
    }
}

// MARK: - Версия в HTML

extension JSONLExporterTests {
    @Test("Filtered HTML export still shows app version")
    func filteredExportStillShowsAppVersion() async throws {
        let moth = self.makeMoth(launchInfo: [LaunchInfo.appVersionKey: Constants.version])
        moth.log(level: .info, message: "Request", category: .network)

        let data = try await moth.export(.html, matching: LogQuery(categories: [.network]))
        let page = try HTMLExporterTests.embeddedPage(in: String(decoding: data, as: UTF8.self))

        #expect(page.launches.first?.info?[LaunchInfo.appVersionKey] == Constants.version)
        #expect(page.entries.map(\.message) == ["Request"])
    }
}

// MARK: - Помощники

private extension JSONLExporterTests {
    /// Создаёт логгер в памяти с отдельным набором настроек
    func makeMoth(
        masking: Moth.Masking? = Moth.Masking(),
        launchInfo: [String: String] = [:]
    ) -> Moth {
        let configuration = Moth.Configuration(
            storage: .inMemory(limit: Constants.storageLimit),
            masking: masking,
            sinks: [],
            launchInfo: launchInfo,
            settingsSuiteName: self.suite
        )

        return Moth(configuration: configuration)
    }
}

extension JSONLExporterTests {
    /// Создаёт логгер с базой SQLite в каталоге и отдельным набором настроек
    fileprivate func makeSQLiteMoth(directory: URL, masking: Moth.Masking) -> Moth {
        let configuration = Moth.Configuration(
            storage: .sqlite(directory: directory),
            masking: masking,
            sinks: [],
            settingsSuiteName: "\(Constants.suitePrefix)\(UUID())"
        )

        return Moth(configuration: configuration)
    }
}

// MARK: - Константы

private extension JSONLExporterTests {
    enum Constants {
        /// Префикс имени набора настроек
        static let suitePrefix = "moth.tests.export."

        /// Версия приложения в записи о запуске
        static let version = "9.9.9"

        /// Лимит хранилища в памяти
        static let storageLimit = 100

        /// Категория, в которой нет записей
        static let missing = LogCategory(rawValue: "missing")

        /// Категория платежей
        static let payments = LogCategory(rawValue: "payments")
    }
}
