#if os(iOS)
import SwiftUI

// MARK: - Начало ленты

extension FeedScreen {
    /// Метка нулевой высоты в самом верху ленты, сообщает своё смещение в координатах прокрутки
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

    /// Следит за пальцем на ленте, пока он на ней, новые записи у начала копятся в плашке
    var touchObserver: some View {
        return TouchObserver { isTouching in
            self.model.setTouching(isTouching)
        }
    }

    /// Прокрутка, которая следит за меткой начала и показывает плашку новых записей
    func trackingTop(_ scroll: some View, proxy: ScrollViewProxy) -> some View {
        return scroll
            .coordinateSpace(name: Constants.scrollSpace)
            .onPreferenceChange(TopOffsetKey.self) { offset in
                self.reportAtTop(offset)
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

// MARK: - Помощники

private extension FeedScreen {
    /// Сообщает модели, у начала ли лента, только при смене, частично видимая строка – не начало
    func reportAtTop(_ offset: CGFloat) {
        let isAtTop = offset >= -Constants.topTolerance

        guard isAtTop != self.isAtTopReported else {
            return
        }

        self.isAtTopReported = isAtTop
        self.model.setAtTop(isAtTop)
    }

    /// Отмечает прокрутку и сбрасывает отметку, когда лента простояла без сдвига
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

    /// Плашка видна, когда есть новые записи и лента остановилась, во время доводки тап не дойдёт
    var isPillVisible: Bool {
        return self.model.pendingCount > .zero && self.isScrolling == false
    }

    /// Плашка «↑ N новых» над нижней панелью: показывает новые записи сразу и идёт к началу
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

/// Смещение метки начала ленты, без метки – далеко от начала
private struct TopOffsetKey: PreferenceKey {
    /// Метки нет на экране – лента не у начала
    static let defaultValue = -CGFloat.infinity

    /// Берёт наибольшее смещение, метка одна
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Константы

private extension FeedScreen {
    enum Constants {
        /// Идентификатор метки начала ленты для прокрутки
        static let topID = "moth.feed.top"

        /// Имя пространства координат прокрутки
        static let scrollSpace = "moth.feed.scroll"

        /// На сколько пунктов метка может уйти под край и лента ещё у начала
        static let topTolerance: CGFloat = 2

        /// Горизонтальный отступ плашки новых записей
        static let pillHorizontalPadding: CGFloat = 14

        /// Вертикальный отступ плашки новых записей
        static let pillVerticalPadding: CGFloat = 7

        /// Прозрачность тени плашки
        static let pillShadowOpacity = 0.25

        /// Радиус тени плашки
        static let pillShadowRadius: CGFloat = 7

        /// Сдвиг тени плашки вниз
        static let pillShadowOffset: CGFloat = 4

        /// Отступ плашки от нижней панели
        static let pillBottomPadding: CGFloat = 8

        /// Длительность появления и исчезновения плашки в секундах
        static let pillAnimationDuration = 0.2

        /// Сколько лента стоит без сдвига до конца прокрутки, в наносекундах
        static let scrollIdleDelay: UInt64 = 250_000_000
    }
}
#endif
