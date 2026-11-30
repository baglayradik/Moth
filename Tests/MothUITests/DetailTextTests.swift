#if os(iOS)
import Foundation
import Testing
@testable import MothCore
@testable import MothUI

/// Entry card text tests: body size, server address, source and launch
struct DetailTextTests {
    /// Under a kilobyte whole bytes, above that tenths of a kilobyte
    @Test("38 and 1536 bytes → 38 B and 1.5 KB in Russian, kilobytes from 1024, en – «1.5 KB»")
    func sizeUsesBytesThenKilobytes() {
        let russian = DetailTextTests.russian

        #expect(DetailText.size(.zero, locale: russian) == "0\u{00A0}Б")
        #expect(DetailText.size(38, locale: russian) == "38\u{00A0}Б")
        #expect(DetailText.size(999, locale: russian) == "999\u{00A0}Б")
        #expect(DetailText.size(1_024, locale: russian) == "1,0\u{00A0}КБ")
        #expect(DetailText.size(1_536, locale: russian) == "1,5\u{00A0}КБ")
        #expect(DetailText.size(1_536, locale: DetailTextTests.english) == "1.5\u{00A0}KB")
    }

    /// Unit is chosen after rounding, almost a megabyte is not shown as 1024 KB
    @Test("1 048 575 bytes → 1.0 MB, not 1024.0 KB")
    func sizeRoundsBeforeChoosingUnit() {
        let russian = DetailTextTests.russian

        #expect(DetailText.size(1_048_575, locale: russian) == "1,0\u{00A0}МБ")
        #expect(DetailText.size(3 * 1_048_576, locale: russian) == "3,0\u{00A0}МБ")
    }

    /// Server address is scheme, host and port without path and query
    @Test("Address with path, query and port → scheme, host and port")
    func originDropsPathAndQuery() {
        #expect(
            DetailText.origin(of: "https://api.example.com/api/v1/login?next=1")
                == "https://api.example.com"
        )
        #expect(DetailText.origin(of: "http://localhost:8080/items") == "http://localhost:8080")
    }

    /// Address without a host is shown as is
    @Test("Address without a host → the address itself")
    func originWithoutHostIsWholeURL() {
        #expect(DetailText.origin(of: "/relative/path") == "/relative/path")
        #expect(DetailText.origin(of: "not a url") == "not a url")
    }

    /// Source is the file name without folders and the line number
    @Test("File with a folder and line → «PaymentService.swift:88»")
    func sourceShowsFileNameAndLine() {
        let source = LogSource(
            file: "Payments/PaymentService.swift",
            function: "validate(card:)",
            line: 88
        )

        #expect(DetailText.source(source) == "PaymentService.swift:88")
    }

    /// Launch shows version and build as the feed separator, then date with time
    @Test("Version and build, build only, nothing → «1.2 (34) · date», «(512) · date», date")
    @MainActor func launchShowsSeparatorVersionAndDateTime() throws {
        let date = Date(timeIntervalSince1970: DetailTextTests.launchTime)
        let utc = try #require(TimeZone(identifier: "UTC"))
        let formatter = DateFormatter()
        formatter.dateStyle = DateFormatter.Style.short
        formatter.timeStyle = DateFormatter.Style.short
        formatter.timeZone = utc
        let dateTime = formatter.string(from: date)

        func launch(_ info: [String: String]) -> String {
            return DetailText.launch(
                LogLaunch(id: UUID(), date: date, info: info),
                timeZone: utc
            )
        }

        let full = [LaunchInfo.appVersionKey: "1.2", LaunchInfo.buildKey: "34"]

        #expect(launch(full) == "1.2 (34) · " + dateTime)
        #expect(launch([LaunchInfo.buildKey: "512"]) == "(512) · " + dateTime)
        #expect(launch([:]) == dateTime)
    }
}

// MARK: - Time zone

extension DetailTextTests {
    /// Entry time is shown in the selected time zone
    @Test("One date in UTC and in Tokyo → «22:13:20.000» and «07:13:20.000»")
    @MainActor func entryTimeFollowsTimeZone() throws {
        let date = Date(timeIntervalSince1970: DetailTextTests.launchTime)
        let utc = try #require(TimeZone(identifier: "UTC"))
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))

        #expect(TimeFormatter(date: date, timeZone: utc).entry == "22:13:20.000")
        #expect(TimeFormatter(date: date, timeZone: tokyo).entry == "07:13:20.000")
    }
}

// MARK: - Helpers

private extension DetailTextTests {
    /// Russian locale
    static let russian = Locale(identifier: "ru_RU")

    /// English locale
    static let english = Locale(identifier: "en_US")

    /// Launch record time
    static let launchTime: TimeInterval = 1_700_000_000
}
#endif
