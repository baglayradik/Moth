#if os(iOS)
import SwiftUI

#if DEBUG
extension MothTheme {
    /// Preview theme with the yellow F5C400 accent and Avenir Next and Menlo fonts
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

    /// Scheme and theme pairs for previews: light, dark and custom
    static let previewVariants: [(scheme: ColorScheme, theme: MothTheme, name: String)] = [
        (ColorScheme.light, MothTheme.system, PreviewConstants.lightName),
        (ColorScheme.dark, MothTheme.system, PreviewConstants.darkName),
        (ColorScheme.light, MothTheme.preview, PreviewConstants.customName),
    ]
}

// MARK: - Constants

private extension MothTheme {
    enum PreviewConstants {
        /// Red component of the yellow F5C400 accent
        static let accentRed = 245.0 / 255.0

        /// Green component of the yellow F5C400 accent
        static let accentGreen = 196.0 / 255.0

        /// Blue component of the yellow F5C400 accent
        static let accentBlue = 0.0

        /// Regular font of the custom theme
        static let regularFont = "AvenirNext-Regular"

        /// Bold font of the custom theme
        static let semiboldFont = "AvenirNext-DemiBold"

        /// Monospaced font of the custom theme
        static let monospacedFont = "Menlo-Regular"

        /// Light preview name
        static let lightName = "Светлая"

        /// Dark preview name
        static let darkName = "Тёмная"

        /// Custom theme preview name
        static let customName = "Жёлтый акцент"
    }
}
#endif
#endif
