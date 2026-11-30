#if os(iOS)
import SwiftUI

// MARK: - Feed top

extension FeedScreen {
    /// Zero-height marker at the top of the feed that reports its offset in scroll coordinates
    var topMarker: some View {
        return Color.clear
            .frame(height: .zero)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: TopOffsetKey.self,
                        value: proxy.frame(in: CoordinateSpace.named(Constants.scrollSpace)).minY
                    )
                }
            )
            .id(Constants.topID)
    }

    /// Scroll view that tracks the top marker to detect movement and show the new entries pill
    func trackingTop(_ scroll: some View, proxy: ScrollViewProxy) -> some View {
        return scroll
            .coordinateSpace(name: Constants.scrollSpace)
            .onPreferenceChange(TopOffsetKey.self) { _ in
                self.markScrolling()
            }
            .overlay(
                self.pendingPill(proxy)
                    .animation(
                        Animation.easeOut(duration: Constants.pillAnimationDuration),
                        value: self.isPillVisible
                    ),
                alignment: Alignment.bottom
            )
    }
}

// MARK: - Helpers

private extension FeedScreen {
    /// Marks scrolling and clears the mark once the feed has stayed still
    func markScrolling() {
        if self.isScrolling == false {
            self.isScrolling = true
        }

        self.scrollIdleTask?.cancel()
        self.scrollIdleTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: Constants.scrollIdleDelay)
            } catch {
                return
            }

            self.isScrolling = false
        }
    }

    /// Pill is visible with new entries once the feed stops, a tap won't land mid-deceleration
    var isPillVisible: Bool {
        return self.model.pendingCount > .zero && self.isScrolling == false
    }

    /// "↑ N new" pill above the bottom bar that shows new entries at once and scrolls to the top
    @ViewBuilder func pendingPill(_ proxy: ScrollViewProxy) -> some View {
        if self.isPillVisible {
            Button {
                self.model.showPending()

                withAnimation {
                    proxy.scrollTo(Constants.topID, anchor: UnitPoint.top)
                }
            } label: {
                Text(verbatim: FeedText.pending(self.model.pendingCount))
                    .font(self.theme.fonts.caption.weight(Font.Weight.semibold))
                    .foregroundColor(self.theme.colors.onAccent)
                    .padding(.horizontal, Constants.pillHorizontalPadding)
                    .padding(.vertical, Constants.pillVerticalPadding)
                    .background(self.theme.colors.accent, in: Capsule())
                    .shadow(
                        color: Color.black.opacity(Constants.pillShadowOpacity),
                        radius: Constants.pillShadowRadius,
                        x: .zero,
                        y: Constants.pillShadowOffset
                    )
            }
            .buttonStyle(PlainButtonStyle())
            .padding(.bottom, Constants.pillBottomPadding)
            .transition(AnyTransition.move(edge: Edge.bottom).combined(with: AnyTransition.opacity))
        }
    }
}

/// Offset of the feed top marker, no marker means far from the top
private struct TopOffsetKey: PreferenceKey {
    /// No marker on screen means the feed is not at the top
    static let defaultValue = -CGFloat.infinity

    /// Takes the largest offset since there is only one marker
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Constants

private extension FeedScreen {
    enum Constants {
        /// Scroll identifier of the feed top marker
        static let topID = "moth.feed.top"

        /// Name of the scroll coordinate space
        static let scrollSpace = "moth.feed.scroll"

        /// Horizontal padding of the new entries pill
        static let pillHorizontalPadding: CGFloat = 14

        /// Vertical padding of the new entries pill
        static let pillVerticalPadding: CGFloat = 7

        /// Pill shadow opacity
        static let pillShadowOpacity = 0.25

        /// Pill shadow radius
        static let pillShadowRadius: CGFloat = 7

        /// Pill shadow downward offset
        static let pillShadowOffset: CGFloat = 4

        /// Pill spacing above the bottom bar
        static let pillBottomPadding: CGFloat = 8

        /// Pill appear and disappear duration in seconds
        static let pillAnimationDuration = 0.2

        /// How long the feed must stay still before scrolling ends, in nanoseconds
        static let scrollIdleDelay: UInt64 = 250_000_000
    }
}
#endif
