#if os(iOS)
import CoreGraphics
import Foundation
import MothCore

extension ActivityStrip {
    /// Pure range selection logic of the activity strip
    enum Selection {
        /// Edge of the selected range
        enum Edge: Equatable {
            /// Range start
            case lower

            /// Range end
            case upper
        }

        /// Strip period from the first bucket start to the last bucket end, nil without buckets
        nonisolated static func period(of buckets: [LogSummary.Bucket]) -> Range<Date>? {
            guard let first = buckets.first, let last = buckets.last, first.from < last.to else {
                return nil
            }

            return first.from..<last.to
        }

        /// Time range under a drag not snapped to buckets, nil if it has zero width
        nonisolated static func range(
            forDragFrom start: CGFloat,
            to end: CGFloat,
            width: CGFloat,
            period: Range<Date>
        ) -> Range<Date>? {
            let first = ActivityStrip.Selection.time(at: start, width: width, period: period)
            let second = ActivityStrip.Selection.time(at: end, width: width, period: period)

            guard first != second else {
                return nil
            }

            return min(first, second)..<max(first, second)
        }

        /// Bucket range under a tap, tapping the selected bucket again clears the selection
        nonisolated static func range(
            forTapAt position: CGFloat,
            width: CGFloat,
            buckets: [LogSummary.Bucket],
            current: Range<Date>?
        ) -> Range<Date>? {
            guard buckets.isEmpty == false, width > CGFloat.zero else {
                return nil
            }

            let bucket = buckets[
                ActivityStrip.Selection.index(at: position, width: width, count: buckets.count)
            ]
            let range = bucket.from..<bucket.to

            return range == current ? nil : range
        }

        /// Selection edge under the finger, the nearest one for a narrow selection, nil far away
        nonisolated static func edge(
            at position: CGFloat,
            width: CGFloat,
            period: Range<Date>,
            selection: Range<Date>?
        ) -> Edge? {
            guard let selection else {
                return nil
            }

            let lower = ActivityStrip.Selection.position(
                of: selection.lowerBound,
                width: width,
                period: period
            )
            let upper = ActivityStrip.Selection.position(
                of: selection.upperBound,
                width: width,
                period: period
            )
            let toLower = abs(position - lower)
            let toUpper = abs(position - upper)

            guard min(toLower, toUpper) <= Constants.grabRadius else {
                return nil
            }

            return toLower < toUpper ? Edge.lower : Edge.upper
        }

        /// Selection after dragging an edge, the opposite edge stays and the edges swap past it
        nonisolated static func range(
            moving edge: Edge,
            to position: CGFloat,
            width: CGFloat,
            period: Range<Date>,
            selection: Range<Date>
        ) -> Range<Date>? {
            let moved = ActivityStrip.Selection.time(at: position, width: width, period: period)
            let fixed: Date

            switch edge {
            case .lower:
                fixed = selection.upperBound

            case .upper:
                fixed = selection.lowerBound
            }

            guard moved != fixed else {
                return nil
            }

            return min(moved, fixed)..<max(moved, fixed)
        }

        /// Selection segment on the strip, at least the minimum width and inside it, nil off-period
        nonisolated static func brush(
            for selection: Range<Date>,
            width: CGFloat,
            period: Range<Date>,
            minimumWidth: CGFloat
        ) -> ClosedRange<CGFloat>? {
            guard
                width > minimumWidth,
                selection.upperBound > period.lowerBound,
                selection.lowerBound < period.upperBound
            else {
                return nil
            }

            let lower = ActivityStrip.Selection.position(
                of: selection.lowerBound,
                width: width,
                period: period
            )
            let upper = ActivityStrip.Selection.position(
                of: selection.upperBound,
                width: width,
                period: period
            )

            guard upper - lower < minimumWidth else {
                return lower...upper
            }

            let centered = (lower + upper) / 2 - minimumWidth / 2
            let start = min(max(centered, .zero), width - minimumWidth)

            return start...(start + minimumWidth)
        }

        /// Edge label offsets: centered on their edge, inside the strip and not overlapping
        nonisolated static func labelOffsets(
            lower: CGFloat,
            upper: CGFloat,
            lowerWidth: CGFloat,
            upperWidth: CGFloat,
            width: CGFloat,
            gap: CGFloat
        ) -> (lower: CGFloat, upper: CGFloat) {
            let lastFirst = width - lowerWidth - upperWidth - gap
            var first = min(max(.zero, lower - lowerWidth / 2), lastFirst)
            var second = min(width - upperWidth, max(.zero, upper - upperWidth / 2))

            if first + lowerWidth + gap > second {
                second = min(width - upperWidth, first + lowerWidth + gap)
                first = max(.zero, min(first, second - lowerWidth - gap))
            }

            return (first, second)
        }

        /// Strip coordinate of a time, the strip edge outside the period
        nonisolated static func position(
            of date: Date,
            width: CGFloat,
            period: Range<Date>
        ) -> CGFloat {
            let span = period.upperBound.timeIntervalSince(period.lowerBound)

            guard span > .zero else {
                return .zero
            }

            let fraction = date.timeIntervalSince(period.lowerBound) / span

            return CGFloat(min(max(fraction, .zero), 1)) * width
        }

        /// Time at a coordinate, the period edge beyond the strip edges
        nonisolated static func time(
            at position: CGFloat,
            width: CGFloat,
            period: Range<Date>
        ) -> Date {
            guard width > CGFloat.zero else {
                return period.lowerBound
            }

            let fraction = Double(min(max(position, .zero), width) / width)
            let span = period.upperBound.timeIntervalSince(period.lowerBound)

            return period.lowerBound.addingTimeInterval(fraction * span)
        }
    }
}

// MARK: - Helpers

private extension ActivityStrip.Selection {
    /// Bucket index at a coordinate, the outermost bucket beyond the strip edges
    nonisolated static func index(at position: CGFloat, width: CGFloat, count: Int) -> Int {
        guard width > CGFloat.zero else {
            return Int.zero
        }

        let index = Int((position / width * CGFloat(count))
            .rounded(FloatingPointRoundingRule.down))

        return min(max(index, Int.zero), count - 1)
    }
}

// MARK: - Constants

private extension ActivityStrip.Selection {
    enum Constants {
        /// Distance from a selection edge in points within which the finger grabs it
        static let grabRadius: CGFloat = 22
    }
}
#endif
