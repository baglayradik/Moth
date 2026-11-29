#if os(iOS)
import SwiftUI

#if DEBUG
extension MothTheme {
    /// Тема превью с жёлтым акцентом F5C400 и шрифтами Avenir Next и Menlo
    static let preview: MothTheme = {
        var colors = MothTheme.Colors.system
        colors.accent = Color(
            red: PreviewConstants.accentRed,
            green: PreviewConstants.accentGreen,
            blue: PreviewConstants.accentBlue
        )

        return MothTheme(
            colors: colors,
            fonts: MothTheme.Fonts.custom(
                regular: PreviewConstants.regularFont,
                semibold: PreviewConstants.semiboldFont,
                monospaced: PreviewConstants.monospacedFont
            )
        )
    }()

    /// Пары схемы и темы для превью: светлая, тёмная и кастомная
    static let previewVariants: [(scheme: ColorScheme, theme: MothTheme, name: String)] = [
        (ColorScheme.light, MothTheme.system, PreviewConstants.lightName),
        (ColorScheme.dark, MothTheme.system, PreviewConstants.darkName),
        (ColorScheme.light, MothTheme.preview, PreviewConstants.customName),
    ]
}

// MARK: - Константы

private extension MothTheme {
    enum PreviewConstants {
        /// Красная составляющая жёлтого акцента F5C400
        static let accentRed = 245.0 / 255.0

        /// Зелёная составляющая жёлтого акцента F5C400
        static let accentGreen = 196.0 / 255.0

        /// Синяя составляющая жёлтого акцента F5C400
        static let accentBlue = 0.0

        /// Обычный шрифт кастомной темы
        static let regularFont = "AvenirNext-Regular"

        /// Полужирный шрифт кастомной темы
        static let semiboldFont = "AvenirNext-DemiBold"

        /// Моноширинный шрифт кастомной темы
        static let monospacedFont = "Menlo-Regular"

        /// Название светлого превью
        static let lightName = "Светлая"

        /// Название тёмного превью
        static let darkName = "Тёмная"

        /// Название превью кастомной темы
        static let customName = "Жёлтый акцент"
    }
}
#endif
#endif
