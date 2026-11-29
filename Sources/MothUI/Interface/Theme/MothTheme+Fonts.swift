#if os(iOS)
import SwiftUI

extension MothTheme {
    /// Theme fonts
    public struct Fonts: Sendable {
        /// Font of launch section headers in the feed
        public var title: Font

        /// Font of sheet titles and the entry title on the detail screen
        public var headline: Font

        /// Body text font
        public var body: Font

        /// Font of entry rows, chips, segments and key-value rows
        public var subheadline: Font

        /// Small text font
        public var caption: Font

        /// Monospaced small text font
        public var monospacedCaption: Font

        /// System fonts that support Dynamic Type
        public static let system = Fonts(
            title: Font.title3.weight(Font.Weight.semibold),
            headline: Font.headline,
            body: Font.body,
            subheadline: Font.subheadline,
            caption: Font.caption,
            monospacedCaption: Font.system(Font.TextStyle.caption, design: Font.Design.monospaced)
        )

        /// App fonts by name, sized like the system styles and scaled with Dynamic Type
        public static func custom(regular: String, semibold: String, monospaced: String) -> Fonts {
            let title = Constants.titleSize
            let body = Constants.bodySize
            let subheadline = Constants.subheadlineSize
            let caption = Constants.captionSize
            let style = Font.TextStyle.self

            return Fonts(
                title: Font.custom(semibold, size: title, relativeTo: style.title3),
                headline: Font.custom(semibold, size: body, relativeTo: style.headline),
                body: Font.custom(regular, size: body, relativeTo: style.body),
                subheadline: Font.custom(regular, size: subheadline, relativeTo: style.subheadline),
                caption: Font.custom(regular, size: caption, relativeTo: style.caption),
                monospacedCaption: Font.custom(monospaced, size: caption, relativeTo: style.caption)
            )
        }
    }
}

// MARK: - Константы

private extension MothTheme.Fonts {
    enum Constants {
        /// Размер title3 в пунктах
        static let titleSize = 20.0

        /// Размер body и headline в пунктах
        static let bodySize = 17.0

        /// Размер subheadline в пунктах
        static let subheadlineSize = 15.0

        /// Размер caption в пунктах
        static let captionSize = 12.0
    }
}
#endif
