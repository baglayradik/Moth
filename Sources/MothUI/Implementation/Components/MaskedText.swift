#if os(iOS)
import Foundation
import SwiftUI

/// Text in which masked values are shown dimmed with a lock
struct MaskedText: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Source text
    private let text: String

    /// Break anywhere, without syllable hyphenation
    private let breaksAnywhere: Bool

    /// Trailing text in the secondary color on the same line, such as a JSON comma
    private let suffix: String?

    /// Creates text with masked values highlighted
    /// - parameter text: Source text
    /// - parameter breaksAnywhere: Break anywhere, like values in a monospaced font
    /// - parameter suffix: Trailing text in the secondary color, wraps along with the text
    init(_ text: String, breaksAnywhere: Bool = false, suffix: String? = nil) {
        self.text = text
        self.breaksAnywhere = breaksAnywhere
        self.suffix = suffix
    }

    /// Text content
    var body: some View {
        let segments = Self.segments(of: self.text)
        let spoken = segments.map { segment -> String in
            switch segment {
            case .plain(let string):
                return string

            case .masked:
                return Strings.text(Constants.maskedKey)
            }
        }

        let body = segments.reduce(Text(verbatim: "")) { result, segment in
            return result + self.run(for: segment)
        }
        let tail = self.suffix.map { suffix in
            return Text(verbatim: suffix).foregroundColor(self.theme.colors.secondaryText)
        }

        return (tail.map { tail in return body + tail } ?? body)
            .accessibilityLabel(spoken.joined(separator: " "))
    }
}

extension MaskedText {
    /// Part of the text, regular or masked
    enum Segment: Equatable {
        /// Regular text
        case plain(String)

        /// Masked value, `***` and up to two characters
        case masked(String)
    }

    /// Splits the text into regular and masked parts by the HTML export rule
    nonisolated static func segments(of text: String) -> [Segment] {
        let source = text as NSString
        var result = [Segment]()
        var position = Int.zero

        let whole = NSRange(location: Int.zero, length: source.length)

        for match in Constants.mask.matches(in: text, range: whole) {
            if match.range.location > position {
                let range = NSRange(location: position, length: match.range.location - position)
                result.append(Segment.plain(source.substring(with: range)))
            }

            result.append(Segment.masked(source.substring(with: match.range)))
            position = match.range.location + match.range.length
        }

        if position < source.length {
            result.append(Segment.plain(source.substring(from: position)))
        }

        return result
    }
}

// MARK: - Line breaking

extension MaskedText {
    /// Inserts an invisible break between characters so the line wraps anywhere without hyphens
    nonisolated static func breakable(_ text: String) -> String {
        return text.map { character in return String(character) }
            .joined(separator: Constants.breakOpportunity)
    }
}

// MARK: - Helpers

private extension MaskedText {
    /// Part of the text as it should be shown
    func shown(_ string: String) -> String {
        return self.breaksAnywhere ? MaskedText.breakable(string) : string
    }

    /// Builds a styled text fragment for the part
    func run(for segment: Segment) -> Text {
        switch segment {
        case .plain(let string):
            return Text(verbatim: self.shown(string))

        case .masked(let string):
            let lock = Text(Image(systemName: Constants.lockImage))
            let value = Text(verbatim: Constants.gap + self.shown(string))
                .font(self.theme.fonts.monospacedCaption)

            return (lock + value).foregroundColor(self.theme.colors.secondaryText)
        }
    }
}

// MARK: - Constants

private extension MaskedText {
    enum Constants {
        /// Mask rule as in the HTML export
        // swiftlint:disable:next force_try
        static let mask = try! NSRegularExpression(pattern: #"\*{3}[^\s'"&,;)\]}]{0,2}"#)

        /// Accessibility label key of a masked value
        static let maskedKey = "mask.masked"

        /// System name of the lock image
        static let lockImage = "lock.fill"

        /// Gap between the lock and the value
        static let gap = " "

        /// Invisible zero-width space, a possible line break point
        static let breakOpportunity = "\u{200B}"
    }
}

// MARK: - Previews

#if DEBUG
struct MaskedText_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            MaskedText("phone ***67 and *** in a long text that wraps over lines")
                .padding()
                .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
