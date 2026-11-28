#if os(iOS)
import Foundation
import Testing
@testable import MothCore
@testable import MothUI

/// Тесты выбора диапазона на полосе активности
struct ActivitySelectionTests {
    /// Четыре интервала по секунде, начало в нуле
    private let buckets = (0..<4).map { index in
        return LogSummary.Bucket(
            from: Date(timeIntervalSince1970: Double(index)),
            to: Date(timeIntervalSince1970: Double(index + 1)),
            total: 1,
            warnings: 0,
            errors: 0
        )
    }

    /// Период полосы шириной 400, по 100 пунктов на секунду
    private var period: Range<Date> {
        return Date(timeIntervalSince1970: 0)..<Date(timeIntervalSince1970: 4)
    }

    /// Период полосы – от начала первого интервала до конца последнего
    @Test("Интервалы → период от начала первого до конца последнего, без интервалов – нет")
    func periodSpansAllBuckets() {
        #expect(ActivityStrip.Selection.period(of: self.buckets) == self.period)
        #expect(ActivityStrip.Selection.period(of: []) == nil)
    }

    /// Протягивание даёт точное время под пальцем, а не границы интервалов
    @Test("Протягивание с 120 до 210 → диапазон 1,2–2,1 с, без привязки к интервалам")
    func dragSelectsExactTimes() {
        let range = ActivityStrip.Selection.range(
            forDragFrom: 120,
            to: 210,
            width: 400,
            period: self.period
        )

        #expect(range == Date(timeIntervalSince1970: 1.2)..<Date(timeIntervalSince1970: 2.1))
    }

    /// Протягивание справа налево даёт тот же диапазон
    @Test("Протягивание справа налево → тот же диапазон")
    func dragRightToLeftIsSameRange() {
        let forward = ActivityStrip.Selection.range(
            forDragFrom: 120,
            to: 210,
            width: 400,
            period: self.period
        )
        let backward = ActivityStrip.Selection.range(
            forDragFrom: 210,
            to: 120,
            width: 400,
            period: self.period
        )

        #expect(forward == backward)
    }

    /// Точки за краями полосы прижимаются к краям периода
    @Test("Протягивание за края полосы → весь период")
    func dragClampsToPeriod() {
        let range = ActivityStrip.Selection.range(
            forDragFrom: -50,
            to: 900,
            width: 400,
            period: self.period
        )

        #expect(range == self.period)
    }

    /// Тап выбирает один интервал, повторный тап по нему снимает выбор
    @Test("Тап по интервалу → он выбран, второй тап → выбор снят")
    func tapSelectsSingleBucketAndSecondTapClears() {
        let first = ActivityStrip.Selection.range(
            forTapAt: 150,
            width: 400,
            buckets: self.buckets,
            current: nil
        )

        #expect(first == Date(timeIntervalSince1970: 1)..<Date(timeIntervalSince1970: 2))

        let second = ActivityStrip.Selection.range(
            forTapAt: 160,
            width: 400,
            buckets: self.buckets,
            current: first
        )

        #expect(second == nil)
    }

    /// Тап по другому интервалу заменяет выбор
    @Test("Тап по другому интервалу при выборе → выбран новый интервал")
    func tapOnOtherBucketReplacesSelection() {
        let current = self.buckets[0].from..<self.buckets[0].to
        let range = ActivityStrip.Selection.range(
            forTapAt: 350,
            width: 400,
            buckets: self.buckets,
            current: current
        )

        #expect(range == self.buckets[3].from..<self.buckets[3].to)
    }

    /// Касание рядом с краем выбора хватает этот край, в середине – ни один
    @Test("Касание у левого края → нижний край, у правого → верхний, в середине → ни один")
    func touchNearEdgeGrabsIt() {
        let selection = Date(timeIntervalSince1970: 1)..<Date(timeIntervalSince1970: 2)

        func edge(_ position: CGFloat) -> ActivityStrip.Selection.Edge? {
            return ActivityStrip.Selection.edge(
                at: position,
                width: 400,
                period: self.period,
                selection: selection
            )
        }

        #expect(edge(110) == ActivityStrip.Selection.Edge.lower)
        #expect(edge(190) == ActivityStrip.Selection.Edge.upper)
        #expect(edge(150) == nil)
        #expect(edge(300) == nil)
    }

    /// У узкого выбора края рядом, хватается ближайший
    @Test("Узкий выбор → хватается ближайший к пальцу край")
    func narrowSelectionGrabsNearestEdge() {
        let selection = Date(timeIntervalSince1970: 1)..<Date(timeIntervalSince1970: 1.1)
        let edge = ActivityStrip.Selection.edge(
            at: 108,
            width: 400,
            period: self.period,
            selection: selection
        )

        #expect(edge == ActivityStrip.Selection.Edge.upper)
    }

    /// Без выбора хватать нечего
    @Test("Нет выбора → край не хватается")
    func noSelectionHasNoEdge() {
        let edge = ActivityStrip.Selection.edge(
            at: 100,
            width: 400,
            period: self.period,
            selection: nil
        )

        #expect(edge == nil)
    }

    /// Перетаскивание края двигает его, противоположный остаётся на месте
    @Test("Нижний край на 50 → диапазон 0,5–2 с, верхний на месте")
    func movingEdgeKeepsOppositeBound() {
        let selection = Date(timeIntervalSince1970: 1)..<Date(timeIntervalSince1970: 2)
        let range = ActivityStrip.Selection.range(
            moving: ActivityStrip.Selection.Edge.lower,
            to: 50,
            width: 400,
            period: self.period,
            selection: selection
        )

        #expect(range == Date(timeIntervalSince1970: 0.5)..<Date(timeIntervalSince1970: 2))
    }

    /// Край, перетащенный за противоположный, меняется с ним местами
    @Test("Нижний край за верхний, на 250 → диапазон 2–2,5 с")
    func movingEdgePastOppositeSwapsBounds() {
        let selection = Date(timeIntervalSince1970: 1)..<Date(timeIntervalSince1970: 2)
        let range = ActivityStrip.Selection.range(
            moving: ActivityStrip.Selection.Edge.lower,
            to: 250,
            width: 400,
            period: self.period,
            selection: selection
        )

        #expect(range == Date(timeIntervalSince1970: 2)..<Date(timeIntervalSince1970: 2.5))
    }

    /// Короткий диапазон на длинной полосе всё равно виден: выделение не уже минимума
    @Test("Диапазон меньше пункта → выделение шириной 8 вокруг него")
    func shortSelectionHasMinimumBrushWidth() {
        // 1/128 секунды – 0,78125 пункта, двоичные дроби сравниваются точно
        let selection = Date(timeIntervalSince1970: 1)..<Date(timeIntervalSince1970: 1.0078125)
        let brush = ActivityStrip.Selection.brush(
            for: selection,
            width: 400,
            period: self.period,
            minimumWidth: 8
        )

        #expect(brush == 96.390625...104.390625)
    }

    /// Выделение у края полосы не выходит за неё
    @Test("Короткий диапазон в самом конце → выделение прижато к правому краю")
    func shortSelectionAtEndStaysInside() {
        let selection = Date(timeIntervalSince1970: 3.999)..<Date(timeIntervalSince1970: 4)
        let brush = ActivityStrip.Selection.brush(
            for: selection,
            width: 400,
            period: self.period,
            minimumWidth: 8
        )

        #expect(brush == 392...400)
    }

    /// Выбор вне периода полосы не рисуется
    @Test("Диапазон вне периода полосы → выделения нет")
    func selectionOutsidePeriodHasNoBrush() {
        let selection = Date(timeIntervalSince1970: 10)..<Date(timeIntervalSince1970: 20)
        let brush = ActivityStrip.Selection.brush(
            for: selection,
            width: 400,
            period: self.period,
            minimumWidth: 8
        )

        #expect(brush == nil)
    }

    /// Подписи краёв стоят по центру краёв, а у близких краёв расходятся
    @Test("Далёкие края → подписи по центру, близкие края → подписи раздвинуты на зазор")
    func edgeLabelsCenterAndDoNotOverlap() {
        let apart = ActivityStrip.Selection.labelOffsets(
            lower: 100,
            upper: 300,
            lowerWidth: 60,
            upperWidth: 60,
            width: 400,
            gap: 6
        )

        #expect(apart.lower == 70)
        #expect(apart.upper == 270)

        let close = ActivityStrip.Selection.labelOffsets(
            lower: 200,
            upper: 210,
            lowerWidth: 60,
            upperWidth: 60,
            width: 400,
            gap: 6
        )

        #expect(close.lower == 170)
        #expect(close.upper == 236)
    }

    /// Подписи у краёв полосы не выходят за неё
    @Test("Края у границ полосы → подписи прижаты внутрь")
    func edgeLabelsStayInsideStrip() {
        let offsets = ActivityStrip.Selection.labelOffsets(
            lower: 0,
            upper: 400,
            lowerWidth: 60,
            upperWidth: 60,
            width: 400,
            gap: 6
        )

        #expect(offsets.lower == 0)
        #expect(offsets.upper == 340)
    }

    /// Без интервалов выбирать нечего
    @Test("Пустой список интервалов → тапом ничего не выбрать")
    func noBucketsGivesNoTapSelection() {
        #expect(
            ActivityStrip.Selection.range(forTapAt: 5, width: 100, buckets: [], current: nil) == nil
        )
    }
}
#endif
