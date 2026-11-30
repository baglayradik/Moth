import Foundation
import Testing
@testable import MothCore

struct HTMLExporterTests {
    @Test("Page embeds entries as parsable JSON equal to JSONL export")
    func pageEmbedsEntriesAsParsableJSON() throws {
        let entries = [
            Fixtures.entry(message: "First", payload: AnyLogPayload("screen pay")),
            Fixtures.entry(level: .error, category: .network, network: Fixtures.network()),
            Fixtures.entry(payload: AnyLogPayload(kind: "order", value: .object(["id": .int(7)]))),
        ]

        let page = try HTMLExporter.page(entries)
        let embedded = try HTMLExporterTests.embeddedObject(in: page)
        let lines = String(decoding: JSONLExporter.export(entries), as: UTF8.self)
            .split(separator: "\n")
            .map { line in return try? JSONSerialization.jsonObject(with: Data(line.utf8)) }
        let embeddedEntries = try #require(embedded["entries"] as? [NSDictionary])

        #expect(embeddedEntries == lines.compactMap { line in return line as? NSDictionary })
        #expect(try HTMLExporterTests.embeddedPage(in: page).entries == entries)
    }

    @Test("Script breakout in data is neutralized")
    func scriptBreakoutInDataIsNeutralized() throws {
        let message = "</script><script>alert(1)</script> <!-- & >"
        let entry = Fixtures.entry(
            message: message,
            payload: AnyLogPayload(LogValue.object(["k": LogValue.string("<!--")]))
        )

        let page = try HTMLExporter.page([entry])

        #expect(page.contains("<script>alert(1)") == false)
        #expect(page.contains("</script><script>") == false)
        let openings = page.components(separatedBy: "<!--").count

        #expect(openings == page.components(separatedBy: "-->").count)
        #expect(try HTMLExporterTests.embeddedPage(in: page).entries.first?.message == message)
    }

    @Test("Hostile request method stays inert in page data")
    func hostileRequestMethodStaysInert() throws {
        let method = "x\"><img src=x onerror=alert(1)>"
        let entry = Fixtures.entry(category: .network, network: Fixtures.network(method: method))

        let page = try HTMLExporter.page([entry])
        let embedded = try HTMLExporterTests.embeddedPage(in: page)

        #expect(page.contains("<img") == false)
        #expect(page.contains("onerror=alert(1)>") == false)
        #expect(embedded.entries.first?.network?.request.method == method)
    }

    @Test("Static summary uses app language")
    func staticSummaryUsesAppLanguage() throws {
        let entries = [
            Fixtures.entry(level: .error),
            Fixtures.entry(level: .warning),
            Fixtures.entry(level: .info),
        ]

        let page = try HTMLExporter.page(entries)
        let summary = try HTMLExporterTests.summary(in: page)
        let text = HTMLExporter.Text.self
        let levels = [text.errors, text.warnings, text.info, text.debug]
            .map { title in return "<dt>\(title)</dt>" }
            .joined()

        let strings = [
            text.title,
            text.counts,
            text.app,
            text.errors,
            text.warnings,
            text.info,
            text.debug,
            text.openInBrowser,
        ]

        #expect(["en", "ru"].contains(text.language))
        #expect(strings.allSatisfy { string in return string.hasPrefix("html.") == false })
        #expect(page.contains("<html lang=\"\(text.language)\""))
        #expect(page.contains("<title>\(text.title)</title>"))
        #expect(summary.contains(String(format: text.counts, "3", "1")))
        #expect(summary.contains(levels))
        #expect(summary.contains("<dd>1</dd><dd>1</dd><dd>1</dd><dd>0</dd>"))
        #expect(summary.contains(text.openInBrowser))

        if text.language == "en" {
            #expect(page.contains("<title>Moth logs</title>"))
            #expect(summary.contains("Entries: 3 · launches: 1"))
            #expect(summary.contains("<dt>Errors</dt><dt>Warnings</dt><dt>Info</dt><dt>Debug</dt>"))
            #expect(summary.contains("Open the file in a browser to browse entries and open details"))
        }
    }

    @Test("Export language follows app languages, unknown language falls back to English")
    func exportLanguageFollowsAppLanguages() {
        #expect(HTMLExporter.Text.language(for: ["ru"]) == "ru")
        #expect(HTMLExporter.Text.language(for: ["ru-RU", "en"]) == "ru")
        #expect(HTMLExporter.Text.language(for: ["de", "ru"]) == "ru")
        #expect(HTMLExporter.Text.language(for: ["de"]) == "en")
    }

    @Test("Launches carry info of their launch entry in entry order")
    func launchesCarryInfoOfTheirLaunchEntry() throws {
        let first = UUID()
        let second = UUID()
        let entries = [
            Fixtures.entry(
                category: .lifecycle,
                message: LaunchInfo.message,
                launchID: first,
                payload: AnyLogPayload(LogValue.object([
                    "app_version": LogValue.string("1.2"),
                    "build": LogValue.string("45"),
                ]))
            ),
            Fixtures.entry(message: "Inside first", launchID: first),
            Fixtures.entry(message: "Inside second", launchID: second),
        ]

        let page = try HTMLExporter.page(entries)
        let launches = try HTMLExporterTests.embeddedPage(in: page).launches

        #expect(launches.map(\.id) == [first, second])
        #expect(launches.first?.info?["app_version"] == "1.2")
        #expect(launches.last?.info == nil)
        let summary = try HTMLExporterTests.summary(in: page)

        #expect(summary.contains("\(HTMLExporter.Text.app) 1.2 (45)"))
    }

    @Test("Static summary is visible without JavaScript and hidden once the script runs")
    func staticSummaryIsNotInsideNoscript() throws {
        let page = try HTMLExporter.page([Fixtures.entry(level: .info)])

        // Просмотр файлов iOS не выполняет скрипты и не показывает noscript
        #expect(page.contains("<noscript>") == false)
        #expect(try HTMLExporterTests.summary(in: page).isEmpty == false)
        #expect(page.contains(Constants.summaryHiddenWithScript))
    }

    @Test("User text in static summary is escaped")
    func userTextInSummaryIsEscaped() throws {
        let entry = Fixtures.entry(
            category: .lifecycle,
            message: LaunchInfo.message,
            payload: AnyLogPayload(
                LogValue.object(["app_version": LogValue.string("<b>1</b>")])
            )
        )

        let summary = try HTMLExporterTests.summary(in: try HTMLExporter.page([entry]))

        #expect(summary.contains("\(HTMLExporter.Text.app) &lt;b&gt;1&lt;/b&gt;"))
        #expect(summary.contains("<b>") == false)
    }

    @Test("Slow uses inclusive threshold")
    func slowUsesInclusiveThreshold() throws {
        let page = try HTMLExporter.page([Fixtures.entry()])

        #expect(page.contains("view.dur >= data.slowThreshold * 3000 ? 2"))
        #expect(page.contains("view.dur >= data.slowThreshold * 1000 ? 1"))
    }

    @Test("Page embeds slow threshold and template uses it")
    func pageEmbedsSlowThreshold() throws {
        let page = try HTMLExporter.page([Fixtures.entry()], slowThreshold: 2)
        let embedded = try HTMLExporterTests.embeddedObject(in: page)

        #expect(embedded["slowThreshold"] as? Double == 2)
        #expect(page.contains("data.slowThreshold"))
        #expect(page.contains("> 3000") == false)
    }

    @Test("Page embeds chosen time zone")
    func pageEmbedsChosenTimeZone() throws {
        let page = try HTMLExporter.page(
            [Fixtures.entry()],
            timeZone: try #require(TimeZone(identifier: "Asia/Tokyo"))
        )
        let embedded = try HTMLExporterTests.embeddedObject(in: page)

        #expect(embedded["timeZone"] as? String == "Asia/Tokyo")
    }

    @Test("Page has no unfilled placeholders")
    func pageHasNoUnfilledPlaceholders() throws {
        let page = try HTMLExporter.page([Fixtures.entry()])

        #expect(page.contains("MOTH_DATA") == false)
        #expect(page.contains("MOTH_NOSCRIPT") == false)
        #expect(page.contains("{{") == false)
        #expect(page.hasSuffix("</html>\n"))
    }
}

// MARK: - Данные страницы

extension HTMLExporterTests {
    /// Данные страницы в виде моделей
    struct EmbeddedPage: Decodable {
        /// Записи страницы
        let entries: [LogEntry]

        /// Запуски страницы
        let launches: [EmbeddedLaunch]
    }

    /// Запуск в данных страницы
    struct EmbeddedLaunch: Decodable {
        /// Идентификатор запуска
        let id: UUID

        /// Метаданные записи о запуске
        let info: [String: String]?
    }

    /// JSON из блока moth-data
    static func embeddedData(in page: String) throws -> Data {
        let start = try #require(page.range(of: Constants.dataOpening))
        let end = try #require(
            page.range(of: Constants.scriptClosing, range: start.upperBound..<page.endIndex)
        )

        return Data(page[start.upperBound..<end.lowerBound].utf8)
    }

    /// Данные страницы, разобранные в модели
    static func embeddedPage(in page: String) throws -> EmbeddedPage {
        let data = try HTMLExporterTests.embeddedData(in: page)

        return try JSONDecoder.moth().decode(EmbeddedPage.self, from: data)
    }

    /// Данные страницы, разобранные JSONSerialization
    static func embeddedObject(in page: String) throws -> [String: Any] {
        let data = try HTMLExporterTests.embeddedData(in: page)
        let object = try JSONSerialization.jsonObject(with: data)

        return try #require(object as? [String: Any])
    }

    /// Содержимое сводки без JavaScript
    static func summary(in page: String) throws -> String {
        let start = try #require(page.range(of: Constants.summaryOpening))
        let end = try #require(page.range(of: Constants.summaryClosing, range: start.upperBound..<page.endIndex))

        return String(page[start.upperBound..<end.lowerBound])
    }
}

// MARK: - Константы

private extension HTMLExporterTests {
    enum Constants {
        /// Начало блока данных
        static let dataOpening = "<script type=\"application/json\" id=\"moth-data\">"

        /// Конец блока script
        static let scriptClosing = "</script>"

        /// Начало сводки без JavaScript
        static let summaryOpening = "<div class=\"nojs\">"

        /// Конец сводки без JavaScript
        static let summaryClosing = "</p></div>"

        /// Правило, которое прячет сводку, когда скрипт страницы запустился
        static let summaryHiddenWithScript = ".js .nojs"
    }
}
