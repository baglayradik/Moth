#if os(iOS)
import Foundation
import MothCore
import Testing
@testable import MothUI

/// Feed row content tests
struct LogRowPropsTests {
    /// Successful request shows code, method and duration, subtitle is the host
    @Test("Successful request → success code, method, duration, host in the subtitle")
    func networkSuccessHasStatusMethodDuration() {
        let entry = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(code: 200, duration: 0.08)
        )

        let content = LogRowPropsTests.make(entry)

        #expect(content.title == "/v1/items?page=2")
        #expect(content.subtitle == "api.example.com")
        #expect(content.badges == [
            LogRow.Badges.Item(
                text: "200",
                tone: LogRow.Badges.Tone.success,
                monospaced: false
            ),
            LogRow.Badges.Item(
                text: "POST",
                tone: LogRow.Badges.Tone.neutral,
                monospaced: true
            ),
            LogRow.Badges.Item(
                text: "80 мс",
                tone: LogRow.Badges.Tone.neutral,
                monospaced: false
            )
        ])
    }

    /// Request without a response shows a "No response" badge in the error color
    @Test("Request without a response → No response badge with error tone")
    func noResponseIsErrorBadge() {
        let entry = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(code: nil, duration: nil)
        )

        let content = LogRowPropsTests.make(entry)

        #expect(content.badges.first?.text == "Нет ответа")
        #expect(content.badges.first?.tone == LogRow.Badges.Tone.error)
        #expect(content.badges.count == 2)
    }

    /// Result tone follows the status level: 3xx warning, 5xx error
    @Test("Response 301 → warning, 503 → error")
    func outcomeToneFollowsStatusLevel() {
        func badge(_ code: Int) -> LogRow.Badges.Item? {
            let entry = LogRowPropsTests.entry(
                network: LogRowPropsTests.record(code: code, duration: nil)
            )

            return LogRowPropsTests.make(entry).badges.first
        }

        #expect(badge(301) == LogRow.Badges.Item(
            text: "301",
            tone: LogRow.Badges.Tone.warning,
            monospaced: false
        ))
        #expect(badge(503) == LogRow.Badges.Item(
            text: "503",
            tone: LogRow.Badges.Tone.error,
            monospaced: false
        ))
    }

    /// Parsing error shows the status name, not the response code
    @Test("Parse error → Parse error badge with error tone")
    func decodingFailureShowsReasonInErrorTone() {
        let entry = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(code: 200, duration: nil, decodingError: "bad")
        )

        let badge = LogRowPropsTests.make(entry).badges.first

        #expect(badge?.text == "Ошибка разбора")
        #expect(badge?.tone == LogRow.Badges.Tone.error)
    }

    /// Duration from the threshold is a warning, from three thresholds an error
    @Test("Duration >= threshold → warning, >= 3 thresholds → error, less → neutral")
    func slowDurationTones() {
        func tone(_ duration: TimeInterval) -> LogRow.Badges.Tone? {
            let entry = LogRowPropsTests.entry(
                network: LogRowPropsTests.record(code: 200, duration: duration)
            )

            return LogRowPropsTests.make(entry).badges.last?.tone
        }

        #expect(tone(0.5) == LogRow.Badges.Tone.neutral)
        #expect(tone(1) == LogRow.Badges.Tone.warning)
        #expect(tone(2.9) == LogRow.Badges.Tone.warning)
        #expect(tone(3) == LogRow.Badges.Tone.error)
    }

    /// Regular entry shows message, category and level badge under the time
    @Test("Error → message in the title, category only, level badge, badge row empty")
    func logEntryHasLevelBadgeAndCategorySubtitle() {
        let entry = LogRowPropsTests.entry(network: nil)

        let content = LogRowPropsTests.make(entry)

        #expect(content.title == "Card validation failed")
        #expect(content.category == LogCategory(rawValue: "payments"))
        #expect(content.subtitle == nil)
        #expect(content.badges.isEmpty)
        #expect(
            content.level == LogRow.Badges.Item(
                text: LevelFormatter(level: LogLevel.error).title,
                tone: LogRow.Badges.Tone.level(LogLevel.error),
                monospaced: false
            )
        )
    }

    /// Level badge only on warnings and errors, requests included
    @Test("Debug and info → no badge, warning → badge, failed request → badge")
    func levelBadgeOnlyForWarningsAndErrors() {
        func level(_ level: LogLevel) -> LogRow.Badges.Item? {
            return LogRowPropsTests.make(LogRowPropsTests.entry(network: nil, level: level)).level
        }

        let failed = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(url: "https://api.test/v1", code: 500, duration: nil)
        )
        let succeeded = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(url: "https://api.test/v1", code: 200, duration: nil),
            level: LogLevel.info
        )

        #expect(level(LogLevel.debug) == nil)
        #expect(level(LogLevel.info) == nil)
        #expect(level(LogLevel.warning)?.tone == LogRow.Badges.Tone.level(LogLevel.warning))
        #expect(
            LogRowPropsTests.make(failed).level?.tone == LogRow.Badges.Tone.level(LogLevel.error)
        )
        #expect(LogRowPropsTests.make(succeeded).level == nil)
    }

    /// Address without a path gives the title "/", with query "/?q=1"
    @Test("URL without a path → title «/», with query → «/?q=1»")
    func urlWithoutPathTitleIsSlash() {
        func title(_ url: String) -> String {
            let entry = LogRowPropsTests.entry(
                network: LogRowPropsTests.record(url: url, code: 200, duration: nil)
            )

            return LogRowPropsTests.make(entry).title
        }

        #expect(title("https://api.example.com") == "/")
        #expect(title("https://api.example.com?q=1") == "/?q=1")
    }

    /// Address without scheme and host is shown in full in both title and subtitle
    @Test("Address without a host → subtitle and title are the whole address")
    func urlWithoutHostShowsWholeAddress() {
        let entry = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(url: "not a url", code: 200, duration: nil)
        )

        let content = LogRowPropsTests.make(entry)

        #expect(content.subtitle == "not a url")
        #expect(content.title == "not a url")
    }

    /// Empty method gives no method badge
    @Test("Empty method → no method badge")
    func emptyMethodHasNoMethodBadge() {
        let entry = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(code: 200, duration: 0.08, method: "")
        )

        let content = LogRowPropsTests.make(entry)

        #expect(content.badges.map { badge in return badge.text } == ["200", "80 мс"])
    }

    /// Duration is rounded before the unit is chosen and formatted per locale
    @Test("Duration → 80 ms, 0 ms, 1.50 s, 1.00 s for 0.9996 s in Russian, en – «1.00 s»")
    func durationFormatsAndRoundsBeforeChoosingUnit() {
        let russian = Locale(identifier: "ru_RU")
        let english = Locale(identifier: "en_US")

        #expect(DurationFormatter(duration: 0.08, locale: russian).short == "80 мс")
        #expect(DurationFormatter(duration: 0.0004, locale: russian).short == "0 мс")
        #expect(DurationFormatter(duration: 1.5, locale: russian).short == "1,50 с")
        #expect(DurationFormatter(duration: 0.9996, locale: russian).short == "1,00 с")
        #expect(DurationFormatter(duration: 0.9996, locale: english).short == "1.00 s")
        #expect(DurationFormatter(duration: 0.08, locale: english).short == "80 ms")
    }
}

// MARK: - Helpers

private extension LogRowPropsTests {
    /// Row content with Russian locale and a one-second threshold
    static func make(_ entry: LogEntry) -> LogRow.Props {
        return LogRow.Props.make(
            entry: entry,
            slowThreshold: 1,
            locale: Locale(identifier: "ru_RU")
        )
    }

    /// POST network entry, nil code means no response
    static func record(
        url: String = "https://api.example.com/v1/items?page=2",
        code: Int?,
        duration: TimeInterval?,
        method: String = "POST",
        decodingError: String? = nil
    ) -> NetworkRecord {
        return NetworkRecord(
            request: NetworkRecord.Request(url: url, method: method, headers: [:], body: nil),
            response: code.map { code in
                return NetworkRecord.Response(
                    statusCode: code,
                    headers: [:],
                    body: nil,
                    decodingError: decodingError
                )
            },
            failure: nil,
            duration: duration,
            serializationDuration: nil
        )
    }

    /// Log entry with category payments and a level, with or without network payload
    static func entry(network: NetworkRecord?, level: LogLevel = LogLevel.error) -> LogEntry {
        return LogEntry(
            launchID: UUID(),
            level: level,
            category: LogCategory(rawValue: "payments"),
            message: "Card validation failed",
            source: LogSource(file: "Tests.swift", function: "entry", line: 1),
            payload: network.map { network in
                return AnyLogPayload(network)
            }
        )
    }
}
#endif
