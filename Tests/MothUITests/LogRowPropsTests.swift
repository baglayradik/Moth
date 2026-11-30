#if os(iOS)
import Foundation
import MothCore
import Testing
@testable import MothUI

/// Тесты содержимого строки ленты
struct LogRowPropsTests {
    /// Успешный запрос показывает код, метод и длительность, подзаголовок – хост
    @Test("Успешный запрос → код success, метод, длительность, хост в подзаголовке")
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

    /// Запрос без ответа показывает бейдж «Нет ответа» цвета ошибки
    @Test("Запрос без ответа → бейдж «Нет ответа» с тоном error")
    func noResponseIsErrorBadge() {
        let entry = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(code: nil, duration: nil)
        )

        let content = LogRowPropsTests.make(entry)

        #expect(content.badges.first?.text == "Нет ответа")
        #expect(content.badges.first?.tone == LogRow.Badges.Tone.error)
        #expect(content.badges.count == 2)
    }

    /// Тон итога следует уровню статуса: 3xx предупреждение, 5xx ошибка
    @Test("Ответ 301 → warning, 503 → error")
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

    /// Ошибка разбора показывает название статуса, а не код ответа
    @Test("Ошибка разбора → бейдж «Ошибка разбора» с тоном error")
    func decodingFailureShowsReasonInErrorTone() {
        let entry = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(code: 200, duration: nil, decodingError: "bad")
        )

        let badge = LogRowPropsTests.make(entry).badges.first

        #expect(badge?.text == "Ошибка разбора")
        #expect(badge?.tone == LogRow.Badges.Tone.error)
    }

    /// Длительность от порога – предупреждение, от трёх порогов – ошибка
    @Test("Длительность >= порога → warning, >= 3 порогов → error, меньше → neutral")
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

    /// Обычная запись показывает сообщение, категорию и бейдж уровня под временем
    @Test("Ошибка → сообщение в заголовке, только категория, бейдж уровня, ряд бейджей пуст")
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

    /// Бейдж уровня только у предупреждений и ошибок, у запроса тоже
    @Test("Отладка и инфо → без бейджа, предупреждение → бейдж, запрос с ошибкой → бейдж")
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

    /// Адрес без пути даёт заголовок «/», а с query – «/?q=1»
    @Test("URL без пути → заголовок «/», с query → «/?q=1»")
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

    /// Адрес без схемы и хоста показывается целиком и в заголовке, и в подзаголовке
    @Test("Адрес без хоста → подзаголовок и заголовок – весь адрес")
    func urlWithoutHostShowsWholeAddress() {
        let entry = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(url: "not a url", code: 200, duration: nil)
        )

        let content = LogRowPropsTests.make(entry)

        #expect(content.subtitle == "not a url")
        #expect(content.title == "not a url")
    }

    /// Пустой метод не даёт бейджа метода
    @Test("Пустой метод → бейджа метода нет")
    func emptyMethodHasNoMethodBadge() {
        let entry = LogRowPropsTests.entry(
            network: LogRowPropsTests.record(code: 200, duration: 0.08, method: "")
        )

        let content = LogRowPropsTests.make(entry)

        #expect(content.badges.map { badge in return badge.text } == ["200", "80 мс"])
    }

    /// Длительность округляется до выбора единицы и форматируется по локали
    @Test("Длительность → «80 мс», «0 мс», «1,50 с», «1,00 с» для 0,9996 с, en – «1.00 s»")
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

// MARK: - Помощники

private extension LogRowPropsTests {
    /// Содержимое строки с русской локалью и порогом одна секунда
    static func make(_ entry: LogEntry) -> LogRow.Props {
        return LogRow.Props.make(
            entry: entry,
            slowThreshold: 1,
            locale: Locale(identifier: "ru_RU")
        )
    }

    /// Сетевая запись POST, код nil означает отсутствие ответа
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

    /// Запись лога с категорией payments и уровнем, с сетевой нагрузкой или без неё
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
