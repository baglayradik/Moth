#if os(iOS)
import Foundation
import SwiftUI

/// Текст, в котором замаскированные значения показаны приглушённо с замком
struct MaskedText: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Исходный текст
    private let text: String

    /// Переносить в любом месте, без дефисов по слогам
    private let breaksAnywhere: Bool

    /// Хвост второстепенным цветом в той же строке, например запятая JSON
    private let suffix: String?

    /// Создаёт текст с подсветкой замаскированных значений
    /// - parameter text: Исходный текст
    /// - parameter breaksAnywhere: Переносить в любом месте, как значения в моноширинном шрифте
    /// - parameter suffix: Хвост второстепенным цветом, переносится вместе с текстом
    init(_ text: String, breaksAnywhere: Bool = false, suffix: String? = nil) {
        self.text = text
        self.breaksAnywhere = breaksAnywhere
        self.suffix = suffix
    }

    /// Содержимое текста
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
    /// Часть текста, обычная или замаскированная
    enum Segment: Equatable {
        /// Обычный текст
        case plain(String)

        /// Замаскированное значение, `***` и до двух символов
        case masked(String)
    }

    /// Делит текст на обычные и замаскированные части по правилу HTML-экспорта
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

// MARK: - Перенос

extension MaskedText {
    /// Ставит невидимый разрыв между символами: строка переносится где угодно и без дефисов
    nonisolated static func breakable(_ text: String) -> String {
        return text.map { character in return String(character) }
            .joined(separator: Constants.breakOpportunity)
    }
}

// MARK: - Помощники

private extension MaskedText {
    /// Часть текста в том виде, в каком её показывать
    func shown(_ string: String) -> String {
        return self.breaksAnywhere ? MaskedText.breakable(string) : string
    }

    /// Собирает стилизованный фрагмент текста для части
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

// MARK: - Константы

private extension MaskedText {
    enum Constants {
        /// Правило маски как в HTML-экспорте
        // swiftlint:disable:next force_try
        static let mask = try! NSRegularExpression(pattern: #"\*{3}[^\s'"&,;)\]}]{0,2}"#)

        /// Ключ озвучки замаскированного значения
        static let maskedKey = "mask.masked"

        /// Системное имя картинки замка
        static let lockImage = "lock.fill"

        /// Зазор между замком и значением
        static let gap = " "

        /// Невидимый пробел нулевой ширины, место возможного переноса
        static let breakOpportunity = "\u{200B}"
    }
}

// MARK: - Превью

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
