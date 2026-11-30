#if os(iOS)
import MothCore
import SwiftUI
import Testing
@testable import MothUI

/// Level badge color tests
struct BadgeTests {
    /// System theme shows info and debug gray like the neutral badge, warning and error own colors
    @Test("System theme → info and debug in secondary text color, warning and error in their own")
    func systemLevelColorsKeepInfoAndDebugNeutral() {
        let levels = MothTheme.Colors.LevelColors.system
        let neutral = MothTheme.Colors.system.secondaryText

        #expect(levels.color(for: LogLevel.info) == neutral)
        #expect(levels.color(for: LogLevel.debug) == neutral)
        #expect(levels.color(for: LogLevel.warning) == levels.warning)
        #expect(levels.color(for: LogLevel.error) == levels.error)
    }
}
#endif
