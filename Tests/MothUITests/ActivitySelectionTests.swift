#if os(iOS)
import Foundation
import Testing
@testable import MothCore
@testable import MothUI

/// Activity strip range selection tests
struct ActivitySelectionTests {
    /// Four one-second intervals starting at zero
    private let buckets = (0..<4).map { index in
        return LogSummary.Bucket(
            from: Date(timeIntervalSince1970: Double(index)),
            to: Date(timeIntervalSince1970: Double(index + 1)),
            total: 1,
            warnings: 0,
            errors: 0
        )
    }

    /// Strip period 400 wide, 100 points per second
    private var period: Range<Date> {
        return Date(timeIntervalSince1970: 0)..<Date(timeIntervalSince1970: 4)
    }

    /// Strip period is from the start of the first interval to the end of the last
    @Test("Intervals → period from the first start to the last end, none without intervals")
    func periodSpansAllBuckets() {
        #expect(ActivityStrip.Selection.period(of: self.buckets) == self.period)
        #expect(ActivityStrip.Selection.period(of: []) == nil)
    }

    /// Dragging gives the exact time under the finger, not interval bounds
    @Test("Drag from 120 to 210 → range 1.2–2.1 s, not snapped to intervals")
    func dragSelectsExactTimes() {
        let range = ActivityStrip.Selection.range(
            forDragFrom: 120,
            to: 210,
            width: 400,
            period: self.period
        )

        #expect(range == Date(timeIntervalSince1970: 1.2)..<Date(timeIntervalSince1970: 2.1))
    }

    /// Dragging right to left gives the same range
    @Test("Drag from right to left → the same range")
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

    /// Points beyond the strip edges clamp to the period edges
    @Test("Drag past the strip edges → the whole period")
    func dragClampsToPeriod() {
        let range = ActivityStrip.Selection.range(
            forDragFrom: -50,
            to: 900,
            width: 400,
            period: self.period
        )

        #expect(range == self.period)
    }

    /// Tap selects one interval, a second tap on it clears the selection
    @Test("Tap on an interval → it is selected, second tap → selection cleared")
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

    /// Tap on another interval replaces the selection
    @Test("Tap on another interval while selected → the new interval selected")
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

    /// Touch near a selection edge grabs that edge, in the middle none
    @Test("Touch near the left edge → lower edge, near the right → upper, in the middle → none")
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

    /// Narrow selection has edges close together, the nearest is grabbed
    @Test("Narrow selection → the edge nearest the finger is grabbed")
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

    /// No selection → nothing to grab
    @Test("No selection → no edge is grabbed")
    func noSelectionHasNoEdge() {
        let edge = ActivityStrip.Selection.edge(
            at: 100,
            width: 400,
            period: self.period,
            selection: nil
        )

        #expect(edge == nil)
    }

    /// Dragging an edge moves it, the opposite one stays in place
    @Test("Lower edge to 50 → range 0.5–2 s, upper edge in place")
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

    /// Edge dragged past the opposite one swaps places with it
    @Test("Lower edge past the upper, to 250 → range 2–2.5 s")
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

    /// Short range on a long strip stays visible: the highlight is not narrower than the minimum
    @Test("Range narrower than a point → highlight 8 wide around it")
    func shortSelectionHasMinimumBrushWidth() {
        // 1/128 second is 0.78125 points, binary fractions compare exactly
        let selection = Date(timeIntervalSince1970: 1)..<Date(timeIntervalSince1970: 1.0078125)
        let brush = ActivityStrip.Selection.brush(
            for: selection,
            width: 400,
            period: self.period,
            minimumWidth: 8
        )

        #expect(brush == 96.390625...104.390625)
    }

    /// Highlight at the strip edge does not go beyond it
    @Test("Short range at the very end → highlight pinned to the right edge")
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

    /// Selection outside the strip period is not drawn
    @Test("Range outside the strip period → no highlight")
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

    /// Edge labels are centered on the edges and spread apart when edges are close
    @Test("Distant edges → labels centered, close edges → labels pushed apart by the gap")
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

    /// Labels at the strip edges do not go beyond it
    @Test("Edges at the strip bounds → labels pinned inward")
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

    /// No intervals → nothing to select
    @Test("Empty interval list → nothing to select by tap")
    func noBucketsGivesNoTapSelection() {
        #expect(
            ActivityStrip.Selection.range(forTapAt: 5, width: 100, buckets: [], current: nil) == nil
        )
    }
}
#endif
