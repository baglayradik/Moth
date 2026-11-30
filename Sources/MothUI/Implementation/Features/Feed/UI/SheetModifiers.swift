#if os(iOS)
import SwiftUI

// MARK: - Content-sized sheet height

extension View {
    /// Reports the view height upward, heights of several views add up
    func mothReportHeight() -> some View {
        return self.background(
            GeometryReader { proxy in
                return Color.clear.preference(key: HeightKey.self, value: proxy.size.height)
            }
        )
    }

    /// Calls the action with the sum of heights reported by inner views
    func mothOnHeightChange(_ action: @escaping (CGFloat) -> Void) -> some View {
        return self.onPreferenceChange(HeightKey.self) { height in
            action(height)
        }
    }

    /// Sheet sized to content plus padding, capped at the given height, full screen on iOS 15
    func mothFittedDetent(extra: CGFloat, maxHeight: CGFloat) -> some View {
        return self.modifier(FittedDetent(extra: extra, maxHeight: maxHeight))
    }
}

/// Sum of heights of views that reported their height
private struct HeightKey: PreferenceKey {
    /// No view reported a height
    static let defaultValue: CGFloat = .zero

    /// Adds up the heights of sibling views
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value += nextValue()
    }
}

/// Sheet height from the content heights plus the grabber, medium before the first measurement
private struct FittedDetent: ViewModifier {
    /// Padding and gaps missing from the reported heights
    let extra: CGFloat

    /// Maximum sheet height, content scrolls beyond it
    let maxHeight: CGFloat

    /// Sum of reported content heights
    @State private var contentHeight: CGFloat = .zero

    /// Content-sized sheet on iOS 16 and later
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16, *) {
            content
                .mothOnHeightChange { height in
                    self.contentHeight = height
                }
                .presentationDetents([self.detent])
                .presentationDragIndicator(Visibility.visible)
        } else {
            content
        }
    }

    /// Content-based height, medium until there is a measurement or a limit
    @available(iOS 16, *)
    var detent: PresentationDetent {
        guard self.contentHeight > .zero, self.maxHeight > .zero else {
            return PresentationDetent.medium
        }

        return PresentationDetent.height(min(self.contentHeight + self.extra, self.maxHeight))
    }
}

// MARK: - Sheet background

extension View {
    /// Theme background before iOS 26 so the bar card stands out, system glass on iOS 26
    @ViewBuilder
    func mothSheetBackground(_ color: Color) -> some View {
        // The system sheet glass appears only when built with the iOS 26 SDK
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            self
        } else {
            self.background(color.ignoresSafeArea())
        }
        #else
        self.background(color.ignoresSafeArea())
        #endif
    }
}
#endif
