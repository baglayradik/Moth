#if os(iOS)
import Foundation
import Testing
@testable import MothCore
@testable import MothUI

/// Feed text tests: launch problems banner and new entries pill
struct FeedTextTests {
    /// Banner declines both numbers and makes them link buttons
    @Test("6 ошибок и 16 медленных → русские формы, числа – ссылки на свои фильтры")
    func bannerWithBothCountsLinksEachPart() {
        let text = FeedText.banner(errors: 6, slow: 16, locale: FeedTextTests.russian)

        #expect(
            String(text.characters)
                == "За этот запуск 6\u{00A0}ошибок и 16\u{00A0}медленных запросов"
        )
        #expect(FeedTextTests.links(in: text) == [
            FeedTextTests.Link(text: "6\u{00A0}ошибок", link: FeedText.Link.errors),
            FeedTextTests.Link(
                text: "16\u{00A0}медленных запросов",
                link: FeedText.Link.slow
            ),
        ])
    }

    /// Russian one, few and many forms for errors and slow requests, 11–14 are many
    @Test("2, 21, 11 и 14 → «2 ошибки», «21 медленный запрос», «11 ошибок», «14 медленных»")
    func bannerUsesRussianPluralForms() {
        let russian = FeedTextTests.russian

        #expect(
            String(FeedText.banner(errors: 2, slow: 3, locale: russian).characters)
                == "За этот запуск 2\u{00A0}ошибки и 3\u{00A0}медленных запроса"
        )
        #expect(
            String(FeedText.banner(errors: 21, slow: 21, locale: russian).characters)
                == "За этот запуск 21\u{00A0}ошибка и 21\u{00A0}медленный запрос"
        )
        #expect(
            String(FeedText.banner(errors: 11, slow: 14, locale: russian).characters)
                == "За этот запуск 11\u{00A0}ошибок и 14\u{00A0}медленных запросов"
        )
        #expect(
            String(FeedText.banner(errors: 14, slow: 11, locale: russian).characters)
                == "За этот запуск 14\u{00A0}ошибок и 11\u{00A0}медленных запросов"
        )
    }

    /// Part with a zero counter is hidden together with the conjunction
    @Test("Ноль ошибок или ноль медленных → эта часть и «и» опущены")
    func bannerOmitsZeroPart() {
        let russian = FeedTextTests.russian
        let onlyErrors = FeedText.banner(errors: 1, slow: .zero, locale: russian)
        let onlySlow = FeedText.banner(errors: .zero, slow: 1, locale: russian)

        #expect(String(onlyErrors.characters) == "За этот запуск 1\u{00A0}ошибка")
        #expect(FeedTextTests.links(in: onlyErrors).map { link in return link.link } == [
            FeedText.Link.errors,
        ])
        #expect(String(onlySlow.characters) == "За этот запуск 1\u{00A0}медленный запрос")
        #expect(FeedTextTests.links(in: onlySlow).map { link in return link.link } == [
            FeedText.Link.slow,
        ])
    }

    /// English singular and plural forms
    @Test("en: 1 и 16 → «1 error», «16 slow requests»")
    func bannerUsesEnglishPluralForms() {
        let english = FeedTextTests.english

        #expect(
            String(FeedText.banner(errors: 1, slow: 16, locale: english).characters)
                == "This launch had 1\u{00A0}error and 16\u{00A0}slow requests"
        )
        #expect(
            String(FeedText.banner(errors: 6, slow: 1, locale: english).characters)
                == "This launch had 6\u{00A0}errors and 1\u{00A0}slow request"
        )
    }

    /// New entries pill declines the number in Russian and English
    @Test("Новые записи → «↑ 1 новая», «↑ 3 новые», «↑ 11 новых», en – «↑ 1 new», «↑ 5 new»")
    func pendingTextUsesPluralForms() {
        let russian = FeedTextTests.russian

        #expect(FeedText.pending(1, locale: russian) == "↑ 1\u{00A0}новая")
        #expect(FeedText.pending(3, locale: russian) == "↑ 3\u{00A0}новые")
        #expect(FeedText.pending(5, locale: russian) == "↑ 5\u{00A0}новых")
        #expect(FeedText.pending(21, locale: russian) == "↑ 21\u{00A0}новая")
        #expect(FeedText.pending(11, locale: russian) == "↑ 11\u{00A0}новых")
        #expect(FeedText.pending(14, locale: russian) == "↑ 14\u{00A0}новых")
        #expect(FeedText.pending(1, locale: FeedTextTests.english) == "↑ 1\u{00A0}new")
        #expect(FeedText.pending(5, locale: FeedTextTests.english) == "↑ 5\u{00A0}new")
    }

    /// Filter sheet label declines the entry count in Russian and English
    @Test("Записи в выборке → «1 запись», «3 записи», «11 записей», en – «1 entry», «5 entries»")
    func filterTotalUsesPluralForms() {
        let russian = FeedTextTests.russian
        let english = FeedTextTests.english

        #expect(FeedText.filterTotal(1, locale: russian) == "1\u{00A0}запись в выборке")
        #expect(FeedText.filterTotal(3, locale: russian) == "3\u{00A0}записи в выборке")
        #expect(FeedText.filterTotal(11, locale: russian) == "11\u{00A0}записей в выборке")
        #expect(FeedText.filterTotal(1, locale: english) == "1\u{00A0}entry in selection")
        #expect(FeedText.filterTotal(5, locale: english) == "5\u{00A0}entries in selection")
    }
}

// MARK: - Filter chips

extension FeedTextTests {
    /// Chip levels go from severe to simple, no selection → "all"
    @Test("Нет выбора → «Уровень: все», инфо и ошибка → «Уровень: Ошибка, Инфо»")
    func levelChipListsLevelsFromSevere() {
        let russian = FeedTextTests.russian

        #expect(FeedText.levelChip([], locale: russian) == "Уровень: все")
        #expect(
            FeedText.levelChip([LogLevel.info, LogLevel.error], locale: russian)
                == "Уровень: Ошибка, Инфо"
        )
        #expect(
            FeedText.levelChip([LogLevel.warning], locale: FeedTextTests.english)
                == "Level: Warning"
        )
    }

    /// Chip categories follow the sheet list order, no selection → only "Category"
    @Test("Нет выбора → «Категория», push и network → в порядке списка шторки")
    func categoryChipFollowsChoicesOrder() {
        let russian = FeedTextTests.russian
        let choices = [LogCategory.network, LogCategory.push, LogCategory.analytics]

        #expect(FeedText.categoryChip([], choices: choices, locale: russian) == "Категория")
        #expect(
            FeedText.categoryChip(
                [LogCategory.push, LogCategory.network],
                choices: choices,
                locale: russian
            ) == "Категория: network, push"
        )
    }
}

// MARK: - Helpers

private extension FeedTextTests {
    /// Text part with a link
    struct Link: Equatable {
        /// Part text
        let text: String

        /// Part link
        let link: FeedText.Link
    }

    /// Russian locale
    static let russian = Locale(identifier: "ru_RU")

    /// English locale
    static let english = Locale(identifier: "en_US")

    /// Banner text parts with links in order
    static func links(in text: AttributedString) -> [Link] {
        return text.runs.compactMap { run in
            guard let url = run.link, let link = FeedText.Link(url: url) else {
                return nil
            }

            return Link(text: String(text[run.range].characters), link: link)
        }
    }
}
#endif
