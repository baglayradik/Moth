#if os(iOS)
import Foundation
import Testing
@testable import MothCore
@testable import MothUI

/// Тесты текстов карточки записи: размера тела, адреса сервера, источника и запуска
struct DetailTextTests {
    /// Меньше килобайта – целые байты, дальше десятые килобайта
    @Test("38 и 1536 байт → «38 Б» и «1,5 КБ», от 1024 – килобайты, по-английски «1.5 KB»")
    func sizeUsesBytesThenKilobytes() {
        let russian = DetailTextTests.russian

        #expect(DetailText.size(.zero, locale: russian) == "0\u{00A0}Б")
        #expect(DetailText.size(38, locale: russian) == "38\u{00A0}Б")
        #expect(DetailText.size(999, locale: russian) == "999\u{00A0}Б")
        #expect(DetailText.size(1_024, locale: russian) == "1,0\u{00A0}КБ")
        #expect(DetailText.size(1_536, locale: russian) == "1,5\u{00A0}КБ")
        #expect(DetailText.size(1_536, locale: DetailTextTests.english) == "1.5\u{00A0}KB")
    }

    /// Единица выбирается после округления, почти мегабайт не показывается как 1024 КБ
    @Test("1 048 575 байт → «1,0 МБ», а не «1024,0 КБ»")
    func sizeRoundsBeforeChoosingUnit() {
        let russian = DetailTextTests.russian

        #expect(DetailText.size(1_048_575, locale: russian) == "1,0\u{00A0}МБ")
        #expect(DetailText.size(3 * 1_048_576, locale: russian) == "3,0\u{00A0}МБ")
    }

    /// Адрес сервера – схема, хост и порт без пути и query
    @Test("Адрес с путём, query и портом → схема, хост и порт")
    func originDropsPathAndQuery() {
        #expect(
            DetailText.origin(of: "https://api.example.com/api/v1/login?next=1")
                == "https://api.example.com"
        )
        #expect(DetailText.origin(of: "http://localhost:8080/items") == "http://localhost:8080")
    }

    /// Адрес без хоста показывается как есть
    @Test("Адрес без хоста → сам адрес")
    func originWithoutHostIsWholeURL() {
        #expect(DetailText.origin(of: "/relative/path") == "/relative/path")
        #expect(DetailText.origin(of: "not a url") == "not a url")
    }

    /// Источник – имя файла без папок и номер строки
    @Test("Файл с папкой и строка → «PaymentService.swift:88»")
    func sourceShowsFileNameAndLine() {
        let source = LogSource(
            file: "Payments/PaymentService.swift",
            function: "validate(card:)",
            line: 88
        )

        #expect(DetailText.source(source) == "PaymentService.swift:88")
    }

    /// Запуск показывает версию и сборку как разделитель ленты, затем дату со временем
    @Test("Версия и сборка, только сборка, ничего → «1.2 (34) · дата», «(512) · дата», дата")
    @MainActor func launchShowsSeparatorVersionAndDateTime() throws {
        let date = Date(timeIntervalSince1970: DetailTextTests.launchTime)
        let utc = try #require(TimeZone(identifier: "UTC"))
        let formatter = DateFormatter()
        formatter.dateStyle = DateFormatter.Style.short
        formatter.timeStyle = DateFormatter.Style.short
        formatter.timeZone = utc
        let dateTime = formatter.string(from: date)

        func launch(_ metadata: [String: String]) -> String {
            return DetailText.launch(
                LogLaunch(id: UUID(), date: date, metadata: metadata),
                timeZone: utc
            )
        }

        let full = [LaunchInfo.appVersionKey: "1.2", LaunchInfo.buildKey: "34"]

        #expect(launch(full) == "1.2 (34) · " + dateTime)
        #expect(launch([LaunchInfo.buildKey: "512"]) == "(512) · " + dateTime)
        #expect(launch([:]) == dateTime)
    }
}

// MARK: - Часовой пояс

extension DetailTextTests {
    /// Время записи показывается в выбранном часовом поясе
    @Test("Одна дата в UTC и в Токио → «22:13:20.000» и «07:13:20.000»")
    @MainActor func entryTimeFollowsTimeZone() throws {
        let date = Date(timeIntervalSince1970: DetailTextTests.launchTime)
        let utc = try #require(TimeZone(identifier: "UTC"))
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))

        #expect(TimeFormatter(date: date, timeZone: utc).entry == "22:13:20.000")
        #expect(TimeFormatter(date: date, timeZone: tokyo).entry == "07:13:20.000")
    }
}

// MARK: - Помощники

private extension DetailTextTests {
    /// Русская локаль
    static let russian = Locale(identifier: "ru_RU")

    /// Английская локаль
    static let english = Locale(identifier: "en_US")

    /// Время записи о запуске
    static let launchTime: TimeInterval = 1_700_000_000
}
#endif
