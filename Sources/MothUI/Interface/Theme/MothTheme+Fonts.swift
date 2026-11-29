#if os(iOS)
import SwiftUI

extension MothTheme {
    /// Шрифты темы
    public struct Fonts: Sendable {
        /// Шрифт заголовков экранов
        public var title: Font

        /// Шрифт заголовков строк и секций
        public var headline: Font

        /// Шрифт основного текста
        public var body: Font

        /// Шрифт заголовков карточек и капсул
        public var subheadline: Font

        /// Шрифт мелкого текста
        public var caption: Font

        /// Моноширинный шрифт мелкого текста
        public var monospacedCaption: Font

        /// Системные шрифты с поддержкой Dynamic Type
        public static let system = Fonts(
            title: Font.title3.weight(Font.Weight.semibold),
            headline: Font.headline,
            body: Font.body,
            subheadline: Font.subheadline,
            caption: Font.caption,
            monospacedCaption: Font.system(Font.TextStyle.caption, design: Font.Design.monospaced)
        )

        /// Шрифты приложения по именам, размеры совпадают с системными стилями и масштабируются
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
