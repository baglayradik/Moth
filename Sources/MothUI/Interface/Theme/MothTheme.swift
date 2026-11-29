#if os(iOS)
import SwiftUI

/// MothUI theme with the colors and fonts of all screens and components
public struct MothTheme: Sendable {
    /// Theme colors
    public var colors: Colors

    /// Theme fonts
    public var fonts: Fonts

    /// Creates a theme from colors and fonts
    public init(colors: Colors = Colors.system, fonts: Fonts = Fonts.system) {
        self.colors = colors
        self.fonts = fonts
    }

    /// Theme built on system dynamic colors and fonts
    public static let system = MothTheme()
}
#endif
