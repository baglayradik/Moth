#if os(iOS)
import SwiftUI

extension View {
    /// Fills the background with glass on iOS 26 and a thin material on earlier versions
    func mothGlass<S: Shape>(in shape: S) -> some View {
        return self.modifier(GlassModifier(shape: shape))
    }
}

/// Glass modifier of the given shape
private struct GlassModifier<S: Shape>: ViewModifier {
    /// Shape of the glass background
    let shape: S

    /// Content on the glass background
    @ViewBuilder
    func body(content: Content) -> some View {
        // Glass exists only in the iOS 26 SDK, older Xcode builds a single material background
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            content.glassEffect(Glass.regular, in: self.shape)
        } else {
            content.background(.ultraThinMaterial, in: self.shape)
        }
        #else
        content.background(.ultraThinMaterial, in: self.shape)
        #endif
    }
}
#endif
