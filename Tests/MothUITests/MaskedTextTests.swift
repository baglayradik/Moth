#if os(iOS)
import Testing
@testable import MothUI

/// Masked text parsing tests
struct MaskedTextTests {
    /// `***` mask with its tail is separated from plain text
    @Test("Text with masks → alternating plain and masked parts")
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
    @Test("Text without a mask → one plain part")
    func segmentsOfPlainTextIsOnePlain() {
        #expect(MaskedText.segments(of: "hello") == [MaskedText.Segment.plain("hello")])
    }

    /// Stop character cuts the mask tail
    @Test("Stop character after a mask → tail cut at it")
    func segmentsStopAtStopCharacters() {
        let segments = MaskedText.segments(of: "token=***ab;x")

        #expect(segments == [
            MaskedText.Segment.plain("token="),
            MaskedText.Segment.masked("***ab"),
            MaskedText.Segment.plain(";x"),
        ])
    }

    /// Four stars are one mask, as in JS
    @Test("Four asterisks → one masked part")
    func segmentsFourStarsIsOneMask() {
        #expect(MaskedText.segments(of: "****") == [MaskedText.Segment.masked("****")])
    }

    /// Closing bracket cuts the mask tail
    @Test("Curly brace after a mask → tail cut at it")
    func segmentsStopAtBrace() {
        #expect(MaskedText.segments(of: "***a}b") == [
            MaskedText.Segment.masked("***a"),
            MaskedText.Segment.plain("}b"),
        ])
    }

    /// Long value wraps anywhere without syllable hyphens
    @Test("Value breakable anywhere → invisible break between characters")
    func breakableInsertsZeroWidthSpaces() {
        #expect(MaskedText.breakable("ab.c") == "a\u{200B}b\u{200B}.\u{200B}c")
    }

    /// Empty string and a single character stay as is
    @Test("Empty string and one character → unchanged")
    func breakableKeepsShortText() {
        #expect(MaskedText.breakable("") == "")
        #expect(MaskedText.breakable("a") == "a")
    }
}
#endif
