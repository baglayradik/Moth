import Foundation
import Testing
@testable import MothCore

/// Payload that counts its encodings
private struct StubCountingPayload: LogPayload {
    /// Payload kind
    static let kind = "counting"

    /// How many times the payload was encoded
    static let encodeCount = Locked(0)

    /// Counts the encoding and encodes an empty object
    func encode(to encoder: any Encoder) throws {
        StubCountingPayload.encodeCount.withLock { count in
            count += 1
        }

        _ = encoder.singleValueContainer()
    }

    /// Creates an empty payload
    init() {}

    /// Decodes an empty payload
    init(from decoder: any Decoder) throws {}
}

final class MothTests: Sendable {
    /// UserDefaults suite name, unique for each test
    private let suite = "\(Constants.suitePrefix)\(UUID())"

    /// Payment request without a query
    private let request = URLRequest(url: Fixtures.Constants.payURL)

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: self.suite)
    }

    // MARK: - Writing and filters

    @Test("Launch entry is written on init")
    func launchEntryIsWrittenOnInit() async throws {
        let moth = self.makeMoth(launchInfo: ["environment": "staging", "os": "custom"])

        let entries = try await moth.entries(matching: LogQuery(order: .oldestFirst))
        let launch = try #require(entries.first)

        #expect(launch.category == .lifecycle)
        #expect(launch.level == .info)
        #expect(launch.message == "App launched")
        #expect(launch.launchID == moth.launchID)
        #expect(launch.payload?.kind == LogValue.kind)

        guard case let LogValue.object(info)? = launch.payload?.value else {
            Issue.record("Launch entry has no launch info in payload")
            return
        }

        #expect(info["device"] != nil)
        #expect(info["environment"] == LogValue.string("staging"))
        #expect(info["os"] == LogValue.string("custom"))
    }

    @Test("Debug entry below minimum level is dropped")
    func debugEntryBelowMinimumLevelIsDropped() async throws {
        let moth = self.makeMoth()

        moth.debug("debug")
        moth.info(Constants.infoMessage)

        #expect(try await self.appEntries(moth).map(\.message) == [Constants.infoMessage])
    }

    @Test("Page reads entries logged just before the call")
    func pageReadsEntriesLoggedJustBefore() async throws {
        let moth = self.makeMoth()

        moth.info(Constants.infoMessage)
        moth.info(Constants.paidMessage)

        let page = try await moth.page(matching: LogQuery(categories: [.general]))

        #expect(page.entries.map(\.message) == [Constants.paidMessage, Constants.infoMessage])
        #expect(page.next == nil)
    }

    @Test("Summary reads entries logged just before the call and clamps bucket count")
    func summaryReadsEntriesLoggedJustBefore() async throws {
        let moth = self.makeMoth()

        moth.info(Constants.infoMessage)
        moth.error(Constants.paidMessage)

        let summary = try await moth.summary(
            matching: LogQuery(categories: [.general], limit: 1),
            bucketCount: -5
        )

        #expect(summary.total == 2)
        #expect(summary.buckets.count == 1)
        #expect(summary.buckets.first?.errors == 1)
    }

    @Test("Rejected entry does not encode payload")
    func rejectedEntryDoesNotEncodePayload() async throws {
        let moth = self.makeMoth()

        moth.debug("debug", payload: StubCountingPayload())
        _ = try await moth.count()

        #expect(StubCountingPayload.encodeCount.withLock { count in return count } == .zero)
    }

    @Test("Entry with storage disabled is not stored but reaches console sink")
    func entryWithStorageDisabledIsNotStoredButReachesConsoleSink() async throws {
        let sink = StubSink(output: .console)
        let moth = self.makeMoth(sinks: [sink])
        moth.setEnabled(false, output: .storage, for: Constants.payments)
        moth.setEnabled(true, output: .console, for: Constants.payments)

        moth.info(Constants.paidMessage, category: Constants.payments)

        #expect(try await self.appEntries(moth).isEmpty)
        let delivered = sink.entries.filter { entry in return entry.category == Constants.payments }
        #expect(delivered.count == 1)
    }

    @Test("Entry with both outputs disabled is dropped")
    func entryWithBothOutputsDisabledIsDropped() async throws {
        let sink = StubSink(output: .console)
        let moth = self.makeMoth(sinks: [sink])
        moth.setEnabled(false, output: .storage, for: Constants.payments)
        moth.setEnabled(false, output: .console, for: Constants.payments)

        moth.info(Constants.paidMessage, category: Constants.payments)

        #expect(try await self.appEntries(moth).isEmpty)
        let delivered = sink.entries.filter { entry in return entry.category == Constants.payments }
        #expect(delivered.isEmpty)
    }

    @Test("Reads see entries logged just before")
    func readsSeeEntriesLoggedJustBefore() async throws {
        let moth = self.makeMoth()

        moth.info(Constants.infoMessage)

        #expect(try await self.appEntries(moth).map(\.message) == [Constants.infoMessage])
    }

    @Test("Concurrent logging keeps every entry")
    func concurrentLoggingKeepsEveryEntry() async throws {
        let moth = self.makeMoth()

        await withTaskGroup(of: Void.self) { group in
            for index in 0..<Constants.concurrentEntryCount {
                group.addTask {
                    moth.info("\(index)")
                }
            }
        }

        #expect(try await moth.count() == Constants.concurrentEntryCount + 1)
    }

    @Test("Concurrent logging and reading on SQLite keeps every entry")
    func concurrentLoggingAndReadingOnSQLite() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let moth = self.makeSQLiteMoth(directory: directory, suite: self.suite)

        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<Constants.concurrentEntryCount {
                group.addTask {
                    moth.info("\(index)")
                }
            }

            group.addTask {
                for _ in 0..<Constants.readRounds {
                    _ = try await moth.entries(matching: LogQuery(limit: Constants.readLimit))
                    _ = try await moth.count()
                }
            }

            try await group.waitForAll()
        }

        #expect(try await moth.count() == Constants.concurrentEntryCount + 1)
    }

    @Test("Categories include configured")
    func categoriesIncludeConfigured() {
        let moth = self.makeMoth(categories: [Constants.payments])

        #expect(moth.categories.contains(Constants.payments))
        #expect(moth.categories.contains(.network))
    }

    @Test("Source location is captured")
    func sourceLocationIsCaptured() async throws {
        let moth = self.makeMoth()

        let line = #line + 1
        moth.info(Constants.infoMessage)

        let source = try #require(try await self.appEntries(moth).first?.source)
        #expect(source.file.hasSuffix("MothTests.swift"))
        #expect(source.line == line)
    }

    // MARK: - Masking and truncation

    @Test("Stored entry is masked by default")
    func storedEntryIsMaskedByDefault() async throws {
        let moth = self.makeMoth()

        moth.info("call", payload: Fixtures.phonePayload(Fixtures.Constants.phone))

        let stored = try await self.appEntries(moth).first
        #expect(stored?.payload?.value == Fixtures.phonePayload(Fixtures.Constants.maskedPhone))
    }

    @Test("Stores unmasked keeps original but sinks get masked")
    func storesUnmaskedKeepsOriginalButSinksGetMasked() async throws {
        let sink = StubSink()
        let moth = self.makeMoth(
            masking: Moth.Masking(keys: ["phone"], storesUnmasked: true),
            sinks: [sink]
        )

        moth.info("call", payload: Fixtures.phonePayload(Fixtures.Constants.phone))

        let stored = try await self.appEntries(moth).first
        let sent = sink.entries.first { entry in return entry.message == "call" }
        #expect(stored?.payload?.value == Fixtures.phonePayload(Fixtures.Constants.phone))
        #expect(sent?.payload?.value == Fixtures.phonePayload(Fixtures.Constants.maskedPhone))
    }

    @Test("Oversized entry with storesUnmasked is stored truncated and masked")
    func oversizedEntryIsStoredTruncatedMasked() async throws {
        let sink = StubSink()
        let moth = self.makeMoth(
            masking: Moth.Masking(keys: ["phone"], storesUnmasked: true),
            sinks: [sink],
            maxTextSize: Constants.smallMaxTextSize
        )

        moth.info(
            String(repeating: "a", count: Constants.longMessageLength),
            payload: Fixtures.phonePayload(Fixtures.Constants.phone)
        )

        let stored = try #require(try await self.appEntries(moth).first)
        let kept = String(repeating: "a", count: Constants.smallMaxTextSize)
        let sent = sink.entries.first { entry in return entry.message.hasPrefix(kept) }
        #expect(stored.message.hasPrefix(kept + "… [truncated"))
        #expect(stored.payload?.value == Fixtures.phonePayload(Fixtures.Constants.maskedPhone))
        #expect(sent?.message.hasPrefix(kept + "… [truncated") == true)
        #expect(sent?.payload?.value == Fixtures.phonePayload(Fixtures.Constants.maskedPhone))
    }

    @Test("Oversized network body with storesUnmasked is exported masked")
    func oversizedNetworkBodyIsExportedMasked() async throws {
        let moth = self.makeMoth(
            masking: Moth.Masking(keys: ["phone"], storesUnmasked: true),
            maxTextSize: Constants.bodyMaxTextSize
        )
        let padding = String(repeating: "a", count: Constants.bodyPaddingLength)
        let body = #"{"phone":"\#(Fixtures.Constants.phone)","pad":"\#(padding)"}"#

        moth.network(
            request: URLRequest(url: Fixtures.Constants.baseURL),
            response: Fixtures.okResponse,
            body: Data(body.utf8),
            duration: Constants.networkDuration
        )

        let json = String(decoding: try await moth.export(.jsonl), as: UTF8.self)
        #expect(json.contains(Fixtures.Constants.phone) == false)
    }

    // MARK: - Network

    @Test("Server error is stored as error and passes warning minimum")
    func serverErrorIsStoredAsErrorAndPassesWarningMinimum() async throws {
        let moth = self.makeMoth(minimumLevel: .warning)

        moth.network(request: self.request, response: try self.response(statusCode: 500), body: nil)
        moth.network(request: self.request, response: try self.response(statusCode: 200), body: nil)

        let entries = try await self.appEntries(moth)
        #expect(entries.map(\.level) == [.error])
        #expect(entries.first?.category == .network)
        #expect(entries.first?.message == Constants.payMessage)
        #expect(entries.first?.network?.status == .serverError(code: 500))
    }

    @Test("Decoding failure is error")
    func decodingFailureIsError() async throws {
        let moth = self.makeMoth()
        let error = CocoaError(.coderReadCorrupt)

        moth.networkDecodingFailed(
            request: self.request,
            response: try self.response(statusCode: 200),
            body: nil,
            error: error
        )
        moth.networkDecodingFailed(request: self.request, response: nil, body: nil, error: error)

        let entries = try await self.appEntries(moth)
        #expect(entries.map(\.level) == [.error, .error])
        #expect(entries.first?.network?.status == .decodingFailure)
        #expect(entries.last?.network?.status == .noResponse)
        #expect(entries.last?.network?.failure?.code == CocoaError.coderReadCorrupt.rawValue)
    }

    @Test("Huge network body round-trips truncated and exports")
    func hugeNetworkBodyRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let moth = self.makeSQLiteMoth(directory: directory, suite: self.suite)
        let body = Data(repeating: UInt8(ascii: "x"), count: Constants.hugeBodySize)

        moth.network(
            request: self.request,
            response: try self.response(statusCode: 200),
            body: body
        )

        let stored = try #require(try await self.appEntries(moth).first?.network?.response?.body)
        let html = try await moth.export(.html)
        let jsonl = try await moth.export(.jsonl)

        #expect(stored.utf8.count < Constants.hugeBodySize)
        #expect(stored.contains("… [truncated"))
        #expect(html.isEmpty == false)
        #expect(jsonl.isEmpty == false)
    }

    @Test("Network message omits query")
    func networkMessageOmitsQuery() async throws {
        let moth = self.makeMoth()
        let query = "phone=\(Fixtures.Constants.phone)"
        let url = try #require(URL(string: "\(Fixtures.Constants.payURLString)?\(query)"))

        moth.network(
            request: URLRequest(url: url),
            response: try self.response(statusCode: 200),
            body: nil
        )

        #expect(try await self.appEntries(moth).first?.message == Constants.payMessage)
    }

    @Test("Network message omits credentials")
    func networkMessageOmitsCredentials() async throws {
        let moth = self.makeMoth()
        let url = try #require(URL(string: Constants.payURLWithCredentials))

        moth.network(
            request: URLRequest(url: url),
            response: try self.response(statusCode: 200),
            body: nil
        )

        #expect(try await self.appEntries(moth).first?.message == Constants.payMessage)
    }

    @Test("Network summary shows path, status and duration")
    func networkSummaryShowsPathStatusAndDuration() {
        let url = Constants.payURLWithQuery
        let success = NetworkRecord(
            request: NetworkRecord.Request(url: url, method: "GET", headers: [:], body: nil),
            response: NetworkRecord.Response(statusCode: 200, headers: [:], body: nil),
            failure: nil,
            duration: 0.1234,
            serializationDuration: nil
        )
        let noDuration = Fixtures.network(statusCode: 404, url: url)
        let noResponse = Fixtures.network(statusCode: nil, url: url)
        let decoding = Fixtures.network(decodingError: "keyNotFound", url: url)
        let rootOnly = Fixtures.network(statusCode: 200, url: Constants.rootURL)

        #expect(Fixtures.entry(network: success).summary == "GET /v1/pay → 200 · 123 ms")
        #expect(Fixtures.entry(network: noDuration).summary == "GET /v1/pay → 404")
        #expect(Fixtures.entry(network: noResponse).summary == "GET /v1/pay → no response")
        #expect(Fixtures.entry(network: decoding).summary == "GET /v1/pay → decoding failed")
        #expect(Fixtures.entry(message: "Hello").summary == "Hello")
        #expect(Fixtures.entry(network: rootOnly).summary == "GET / → 200")
    }

    @Test("Console text has category, summary and compact JSON payload")
    func consoleTextHasCategorySummaryAndPayload() {
        let entry = Fixtures.entry(
            category: Constants.payments,
            message: "Paid",
            payload: AnyLogPayload(
                LogValue.object([
                    "b": LogValue.int(1),
                    "a": LogValue.string("x"),
                ])
            )
        )

        #expect(entry.consoleText == "[payments] Paid\n" + #"{"a":"x","b":1}"#)
    }

    @Test("Console text prints a text payload as is")
    func consoleTextPrintsTextPayloadAsIs() {
        let entry = Fixtures.entry(
            category: Constants.payments,
            message: "Paid",
            payload: AnyLogPayload("plain text")
        )

        #expect(entry.consoleText == "[payments] Paid\nplain text")
    }

    // MARK: - Changes

    @Test("Changes yield appended entry")
    func changesYieldAppendedEntry() async throws {
        let moth = self.makeMoth()
        let changes = moth.changes

        moth.info(Constants.infoMessage)

        let received = await self.collect(changes) { change in
            return MothTests.isAppended(change, message: Constants.infoMessage)
        }

        #expect(received != nil)
        withExtendedLifetime(moth) {}
    }

    @Test("Changes skip console only entries")
    func changesSkipConsoleOnlyEntries() async throws {
        let sink = StubSink(output: .console)
        let moth = self.makeMoth(sinks: [sink])
        moth.setEnabled(false, output: .storage, for: Constants.payments)
        moth.setEnabled(true, output: .console, for: Constants.payments)
        let changes = moth.changes

        moth.info(Constants.paidMessage, category: Constants.payments)
        // Single consumer, so the "paid" event would have arrived before the marker
        moth.info(Constants.markerMessage)

        let received = await self.collect(changes) { change in
            return MothTests.isAppended(change, message: Constants.markerMessage)
        }
        let hasPaid = received?.contains { change in
            return MothTests.isAppended(change, message: Constants.paidMessage)
        }

        #expect(hasPaid == false)
        #expect(sink.entries.contains { entry in return entry.message == Constants.paidMessage })
        withExtendedLifetime(moth) {}
    }

    @Test("Clear removes matching and yields cleared")
    func clearRemovesMatchingAndYieldsCleared() async throws {
        let moth = self.makeMoth()
        let changes = moth.changes
        let query = LogQuery(categories: [Constants.payments])

        moth.info(Constants.paidMessage, category: Constants.payments)
        moth.info("opened", category: .navigation)
        try await moth.clear(matching: query)

        #expect(try await self.appEntries(moth).map(\.message) == ["opened"])

        let received = await self.collect(changes) { change in
            return change == .cleared(query)
        }

        #expect(received != nil)
        withExtendedLifetime(moth) {}
    }

    @Test("Slow changes subscriber keeps only newest events")
    func slowChangesSubscriberKeepsOnlyNewestEvents() async throws {
        let moth = self.makeMoth()
        let changes = moth.changes

        for index in 0..<Constants.slowEntryCount {
            moth.info(String(index))
        }

        _ = try await moth.entries()

        let last = String(Constants.slowEntryCount - 1)
        let received = try #require(await self.collect(changes) { change in
            return MothTests.isAppended(change, message: last)
        })

        #expect(received.count <= Constants.changesBufferLimit)
        withExtendedLifetime(moth) {}
    }

    @Test("Launches list every launch newest first")
    func launchesListEveryLaunchNewestFirst() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        var first: Moth? = self.makeSQLiteMoth(directory: directory, suite: self.suite)
        let firstID = try #require(first).launchID
        _ = try await first?.entries()
        first = nil

        let secondSuite = "\(Constants.suitePrefix)\(UUID())"
        defer { UserDefaults.standard.removePersistentDomain(forName: secondSuite) }
        let second = self.makeSQLiteMoth(directory: directory, suite: secondSuite)
        let launches = try await second.launches()

        #expect(launches.map(\.id) == [second.launchID, firstID])
    }

    @Test("Launch without bundle version has nil version")
    func launchWithoutBundleVersionHasNilVersion() {
        let info = LaunchInfo.values(info: [:])
        let launch = LogLaunch(id: UUID(), date: Date(), info: info)

        #expect(launch.appVersion == nil)
        #expect(launch.build == nil)
        #expect(info["os"] != nil)
    }

    @Test("Launch with bundle version keeps version and build")
    func launchWithBundleVersionKeepsVersionAndBuild() {
        let info: [String: Any] = ["CFBundleShortVersionString": "1.2", "CFBundleVersion": "34"]
        let values = LaunchInfo.values(info: info)

        #expect(values["app_version"] == "1.2")
        #expect(values["build"] == "34")
        #expect(LaunchInfo.values(info: nil)["app_version"] == nil)
    }

    @Test("Invalid slow threshold falls back to default")
    func invalidSlowThresholdFallsBackToDefault() {
        for value in [-1, 0, TimeInterval.nan, TimeInterval.infinity] {
            let moth = Moth(configuration: Moth.Configuration(
                storage: .inMemory(limit: Constants.storageLimit),
                sinks: [],
                settingsSuiteName: self.suite,
                slowRequestThreshold: value
            ))

            #expect(moth.slowRequestThreshold == Moth.Configuration.Constants.slowRequestThreshold)
        }
    }

    @Test("Page oldest first joins without gaps")
    func pageOldestFirstJoinsWithoutGaps() async throws {
        let moth = self.makeMoth()

        for index in 0..<Constants.pagedMessageCount {
            moth.info(String(index))
        }

        let query = LogQuery(order: .oldestFirst)
        var collected: [LogEntry] = []
        var cursor: LogCursor?

        repeat {
            let page = try await moth.page(
                matching: query,
                after: cursor,
                limit: Constants.pagedMessageLimit
            )
            collected += page.entries
            cursor = page.next
        } while cursor != nil

        let expected = try await moth.entries(matching: query)

        #expect(collected.map(\.id) == expected.map(\.id))
        #expect(Set(collected.map(\.id)).count == expected.count)
    }

    @Test("SQLite storage persists across instances")
    func sqliteMothPersistsAcrossInstances() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = self.makeSQLiteMoth(directory: directory, suite: self.suite)
        first.info("persisted")
        _ = try await first.entries()

        let secondSuite = "\(Constants.suitePrefix)\(UUID())"
        defer { UserDefaults.standard.removePersistentDomain(forName: secondSuite) }
        let second = self.makeSQLiteMoth(directory: directory, suite: secondSuite)
        let messages = try await second.entries().map(\.message)

        #expect(messages.contains("persisted"))
    }

    @Test("Export reads every page in order")
    func exportReadsEveryPageInOrder() async throws {
        let moth = self.makeMoth()

        for index in 0..<Constants.pagedEntryCount {
            moth.info(String(index))
        }

        let lines = String(decoding: try await moth.export(.jsonl), as: UTF8.self)
            .split(separator: "\n")
        let lastLine = try #require(lines.last)
        let last = try JSONDecoder.moth().decode(LogEntry.self, from: Data(lastLine.utf8))

        #expect(lines.count == Constants.pagedEntryCount + 1)
        #expect(last.message == String(Constants.pagedEntryCount - 1))
    }

    @Test("Entry read back from SQLite equals the appended one")
    func entryReadBackEqualsAppendedOne() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let moth = self.makeSQLiteMoth(directory: directory, suite: self.suite)
        let changes = moth.changes

        moth.info(Constants.infoMessage)

        let received = await self.collect(changes) { change in
            return MothTests.isAppended(change, message: Constants.infoMessage)
        }
        guard case let .appended(appended)? = received?.last else {
            Issue.record("Appended change did not arrive")
            return
        }

        #expect(try await self.appEntries(moth) == [appended])
    }

    @Test("Clear right after logging leaves no entries")
    func clearRightAfterLoggingLeavesNoEntries() async throws {
        let moth = self.makeMoth()

        for index in 0..<Constants.concurrentEntryCount {
            moth.info("\(index)")
        }
        try await moth.clear()

        #expect(try await moth.count() == .zero)
    }

    @Test("Custom output sink receives entries when storage and console are off")
    func customOutputSinkReceivesEntriesWhenStorageAndConsoleAreOff() async throws {
        let sink = StubSink(output: Constants.customOutput)
        let moth = self.makeMoth(sinks: [sink])
        moth.setEnabled(false, output: .storage, for: Constants.payments)
        moth.setEnabled(false, output: .console, for: Constants.payments)
        moth.setEnabled(true, output: Constants.customOutput, for: Constants.payments)

        moth.info(Constants.paidMessage, category: Constants.payments)

        #expect(try await self.appEntries(moth).isEmpty)
        let delivered = sink.entries.filter { entry in return entry.category == Constants.payments }
        #expect(delivered.map(\.message) == [Constants.paidMessage])
    }

    @Test("Export does not skip rows while retention deletes")
    func exportDoesNotSkipRowsWhileRetentionDeletes() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let maxSize = try await self.prefill(directory: directory)
        let moth = self.makeSQLiteMoth(
            directory: directory,
            suite: self.suite,
            retention: LogRetention(maxSize: .bytes(maxSize))
        )
        let before = try await moth.entries(matching: LogQuery(order: .oldestFirst))

        let writer = Task {
            for index in 0..<Constants.writtenDuringExport {
                moth.info(String(repeating: "w", count: Constants.prefillMessageLength + index % 7))
            }
        }
        let exported = try MothTests.decodedLines(try await moth.export(.jsonl))
        await writer.value
        let after = Set(try await moth.entries().map(\.id))

        let exportedIDs = exported.map(\.id)
        let kept = before.map(\.id).filter { id in return after.contains(id) }

        #expect(Set(exportedIDs).count == exportedIDs.count)
        #expect(kept.allSatisfy(Set(exportedIDs).contains))
        #expect(kept.isEmpty == false)
    }
}

// MARK: - Helpers

private extension MothTests {
    /// Creates an in-memory logger with a separate settings suite
    func makeMoth(
        minimumLevel: LogLevel = .info,
        masking: Moth.Masking? = Moth.Masking(keys: ["phone"]),
        sinks: [any LogSink] = [],
        categories: [LogCategory] = [],
        launchInfo: [String: String] = [:],
        maxTextSize: Int = Constants.defaultMaxTextSize
    ) -> Moth {
        let configuration = Moth.Configuration(
            storage: .inMemory(limit: Constants.storageLimit),
            minimumLevel: minimumLevel,
            masking: masking,
            sinks: sinks,
            categories: categories,
            launchInfo: launchInfo,
            maxTextSize: maxTextSize,
            settingsSuiteName: self.suite
        )

        return Moth(configuration: configuration)
    }

    /// Creates a logger with an SQLite database in a directory and a separate settings suite
    func makeSQLiteMoth(
        directory: URL,
        suite: String,
        retention: LogRetention = LogRetention.defaultLimits
    ) -> Moth {
        let configuration = Moth.Configuration(
            storage: .sqlite(directory: directory),
            retention: retention,
            sinks: [],
            settingsSuiteName: suite
        )

        return Moth(configuration: configuration)
    }

    /// Fills the database with old entries and returns its size, which is also the cleanup limit
    func prefill(directory: URL) async throws -> Int {
        let storage = SQLiteLogStorage(directory: directory)
        let body = String(repeating: "p", count: Constants.prefillMessageLength)
        let entries = (0..<Constants.prefillCount).map { index in
            return Fixtures.entry(
                message: body,
                date: Fixtures.Constants.baseDate.addingTimeInterval(TimeInterval(index))
            )
        }

        try await storage.append(entries)

        let connection = try SQLiteConnection(
            url: directory.appendingPathComponent(SQLiteLogStorage.fileName)
        )
        let pages = try connection.query("PRAGMA page_count", []) { row in
            return row.integer(.zero)
        }
        let size = try connection.query("PRAGMA page_size", []) { row in
            return row.integer(.zero)
        }

        return Int((pages.first ?? .zero) * (size.first ?? .zero))
    }

    /// Entries from JSONL lines
    static func decodedLines(_ data: Data) throws -> [LogEntry] {
        return try String(decoding: data, as: UTF8.self)
            .split(separator: "\n")
            .map { line in
                return try JSONDecoder.moth().decode(LogEntry.self, from: Data(line.utf8))
            }
    }

    /// App entries from oldest to newest, without the launch entry
    func appEntries(_ moth: Moth) async throws -> [LogEntry] {
        return try await moth.entries(matching: LogQuery(order: .oldestFirst))
            .filter { entry in return entry.category != .lifecycle }
    }

    /// Payment request response with the given status code
    func response(statusCode: Int) throws -> HTTPURLResponse {
        let response = HTTPURLResponse(
            url: Fixtures.Constants.payURL,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: nil
        )

        return try #require(response)
    }

    /// Collects changes until a matching one, nil if it does not arrive within two seconds
    func collect(
        _ changes: AsyncStream<LogChange>,
        until isLast: @escaping @Sendable (LogChange) -> Bool
    ) async -> [LogChange]? {
        return await withTaskGroup(of: [LogChange]?.self) { group in
            group.addTask {
                var received = [LogChange]()

                for await change in changes {
                    received.append(change)

                    if isLast(change) {
                        return received
                    }
                }

                return nil
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: Constants.collectTimeout)

                return nil
            }

            let result = await group.next() ?? nil
            group.cancelAll()

            return result
        }
    }

    /// Checks that the change is an added entry with the message
    static func isAppended(_ change: LogChange, message: String) -> Bool {
        guard case let .appended(entry) = change else {
            return false
        }

        return entry.message == message
    }
}

// MARK: - Constants

private extension MothTests {
    enum Constants {
        /// Number of entries written in the slow subscriber test
        static let slowEntryCount = 200

        /// Number of messages written in the paging test
        static let pagedMessageCount = 25

        /// Page size in the paging test
        static let pagedMessageLimit = 10

        /// Number of events kept for a slow subscriber
        static let changesBufferLimit = 100

        /// UserDefaults suite name prefix
        static let suitePrefix = "moth.tests."

        /// Plain entry message
        static let infoMessage = "info"

        /// Entry message in the payments category
        static let paidMessage = "paid"

        /// Message after which the change stream counts as read
        static let markerMessage = "marker"

        /// Root URL without a path
        static let rootURL = "https://api.test"

        /// Category whose settings the tests change
        static let payments: LogCategory = "payments"

        /// Payment network entry message
        static let payMessage = "GET https://api.test/v1/pay"

        /// Payment URL with a query
        static let payURLWithQuery = "https://api.test/v1/pay?id=1"

        /// Payment URL with a login and password
        static let payURLWithCredentials = "https://user:secret@api.test/v1/pay"

        /// In-memory entry limit
        static let storageLimit = 10_000

        /// Default text field size in bytes
        static let defaultMaxTextSize = 32 * 1024

        /// Small field limit so a long message gets truncated
        static let smallMaxTextSize = 16

        /// Length of a message over the small limit
        static let longMessageLength = 40

        /// Text limit that keeps the whole phone in a truncated body
        static let bodyMaxTextSize = 64

        /// Padding that makes a body longer than bodyMaxTextSize
        static let bodyPaddingLength = 200

        /// Duration of a test network exchange in seconds
        static let networkDuration: TimeInterval = 0.1

        /// Number of entries written from parallel tasks
        static let concurrentEntryCount = 1000

        /// How many times the reader reads the log during writing
        static let readRounds = 50

        /// Page size the reader reads
        static let readLimit = 100

        /// Response body size over the field limit, 5 MB
        static let hugeBodySize = 5 * 1024 * 1024

        /// Number of entries exported across several pages
        static let pagedEntryCount = 2_500

        /// Destination of a custom sink, for example Crashlytics
        static let customOutput = LogOutput(rawValue: "crashlytics")

        /// Number of old entries in the database before export
        static let prefillCount = 3_000

        /// Old entry message length
        static let prefillMessageLength = 300

        /// Number of entries written during export
        static let writtenDuringExport = 1_500

        /// How long to wait for the expected change
        static let collectTimeout: UInt64 = 2_000_000_000
    }
}
