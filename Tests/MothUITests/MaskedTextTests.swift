#if os(iOS)
import Testing
@testable import MothUI

/// Тесты разбора текста с маской
struct MaskedTextTests {
    /// Маска `***` с хвостом отделяется от обычного текста
    @Test("Текст с масками → чередование обычных и замаскированных частей")
    func segmentsSplitMaskedValues() {
        let segments = MaskedText.segments(of: "phone ***67 and ***")

        #expect(segments == [
            MaskedText.Segment.plain("phone "),
            MaskedText.Segment.masked("***67"),
            MaskedText.Segment.plain(" and "),
            MaskedText.Segment.masked("***"),
        ])
    }

    /// Текст без маски остаётся одной обычной частью
    @Test("Текст без маски → одна обычная часть")
    func segmentsOfPlainTextIsOnePlain() {
        #expect(MaskedText.segments(of: "hello") == [MaskedText.Segment.plain("hello")])
    }

    /// Стоп-символ обрывает хвост маски
    @Test("Стоп-символ после маски → хвост обрезан по нему")
    func segmentsStopAtStopCharacters() {
        let segments = MaskedText.segments(of: "token=***ab;x")

        #expect(segments == [
            MaskedText.Segment.plain("token="),
            MaskedText.Segment.masked("***ab"),
            MaskedText.Segment.plain(";x"),
        ])
    }

    /// Четыре звезды – одна маска, как в JS
    @Test("Четыре звезды → одна замаскированная часть")
    func segmentsFourStarsIsOneMask() {
        #expect(MaskedText.segments(of: "****") == [MaskedText.Segment.masked("****")])
    }

    /// Закрывающая скобка обрывает хвост маски
    @Test("Фигурная скобка после маски → хвост обрезан по ней")
    func segmentsStopAtBrace() {
        #expect(MaskedText.segments(of: "***a}b") == [
            MaskedText.Segment.masked("***a"),
            MaskedText.Segment.plain("}b"),
        ])
    }

    /// Длинное значение переносится в любом месте без дефисов по слогам
    @Test("Значение с переносом в любом месте → между символами невидимый разрыв")
    func breakableInsertsZeroWidthSpaces() {
        #expect(MaskedText.breakable("ab.c") == "a\u{200B}b\u{200B}.\u{200B}c")
    }

    /// Пустая строка и один символ остаются как есть
    @Test("Пустая строка и один символ → без изменений")
    func breakableKeepsShortText() {
        #expect(MaskedText.breakable("") == "")
        #expect(MaskedText.breakable("a") == "a")
    }
}
#endif
