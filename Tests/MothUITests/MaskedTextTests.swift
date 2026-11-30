#if os(iOS)
import Testing
@testable import MothUI

/// Masked text parsing tests
struct MaskedTextTests {
    /// `***` mask with its tail is separated from plain text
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

    /// Text without a mask stays one plain part
    @Test("Текст без маски → одна обычная часть")
    func segmentsOfPlainTextIsOnePlain() {
        #expect(MaskedText.segments(of: "hello") == [MaskedText.Segment.plain("hello")])
    }

    /// Stop character cuts the mask tail
    @Test("Стоп-символ после маски → хвост обрезан по нему")
    func segmentsStopAtStopCharacters() {
        let segments = MaskedText.segments(of: "token=***ab;x")

        #expect(segments == [
            MaskedText.Segment.plain("token="),
            MaskedText.Segment.masked("***ab"),
            MaskedText.Segment.plain(";x"),
        ])
    }

    /// Four stars are one mask, as in JS
    @Test("Четыре звезды → одна замаскированная часть")
    func segmentsFourStarsIsOneMask() {
        #expect(MaskedText.segments(of: "****") == [MaskedText.Segment.masked("****")])
    }

    /// Closing bracket cuts the mask tail
    @Test("Фигурная скобка после маски → хвост обрезан по ней")
    func segmentsStopAtBrace() {
        #expect(MaskedText.segments(of: "***a}b") == [
            MaskedText.Segment.masked("***a"),
            MaskedText.Segment.plain("}b"),
        ])
    }

    /// Long value wraps anywhere without syllable hyphens
    @Test("Значение с переносом в любом месте → между символами невидимый разрыв")
    func breakableInsertsZeroWidthSpaces() {
        #expect(MaskedText.breakable("ab.c") == "a\u{200B}b\u{200B}.\u{200B}c")
    }

    /// Empty string and a single character stay as is
    @Test("Пустая строка и один символ → без изменений")
    func breakableKeepsShortText() {
        #expect(MaskedText.breakable("") == "")
        #expect(MaskedText.breakable("a") == "a")
    }
}
#endif
