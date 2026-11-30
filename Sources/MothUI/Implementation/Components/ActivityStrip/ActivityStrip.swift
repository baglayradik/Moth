#if os(iOS)
import MothCore
import SwiftUI

/// Activity strip: bucket bars, selection with handles, edge labels and a time scale
struct ActivityStrip: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Time zone of entry times
    @Environment(\.mothTimeZone) private var timeZone

    /// Buckets from older entries to newer ones
    private let buckets: [LogSummary.Bucket]

    /// Range the gesture is drawing right now, reset automatically when the gesture is cancelled
    @GestureState private var dragRange: Range<Date>?

    /// Selected range, its edges are exact times rather than bucket bounds
    @Binding private var selection: Range<Date>?

    /// Width of the range start label, needed to keep the labels from overlapping
    @State private var lowerLabelWidth: CGFloat = .zero

    /// Width of the range end label
    @State private var upperLabelWidth: CGFloat = .zero

    /// Creates a strip from buckets and a binding to the selected range
    init(buckets: [LogSummary.Bucket], selection: Binding<Range<Date>?>) {
        self.buckets = buckets
        self._selection = selection
    }

    /// Strip content
    var body: some View {
        let period = ActivityStrip.Selection.period(of: self.buckets)

        return GeometryReader { proxy in
            VStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
                self.edgeLabels(width: proxy.size.width, period: period)
                self.bars(width: proxy.size.width, period: period)
                self.scale
            }
        }
        .frame(height: Constants.labelHeight + Constants.barsHeight + Constants.scaleHeight
            + Constants.spacing * 2)
        .accessibilityElement(children: AccessibilityChildBehavior.ignore)
        .accessibilityLabel(self.summaryLabel)
    }
}

// MARK: - Selection

private extension ActivityStrip {
    /// Range visible right now: the one being dragged or the selected one
    var activeRange: Range<Date>? {
        return self.dragRange ?? self.selection
    }

    /// Range start and end times above its edges, kept within the strip and not overlapping
    @ViewBuilder
    func edgeLabels(width: CGFloat, period: Range<Date>?) -> some View {
        if let range = self.activeRange,
           let period,
           let brush = ActivityStrip.Selection.brush(
               for: range,
               width: width,
               period: period,
               minimumWidth: Constants.minimumBrushWidth
           ) {
            let offsets = ActivityStrip.Selection.labelOffsets(
                lower: brush.lowerBound,
                upper: brush.upperBound,
                lowerWidth: self.lowerLabelWidth,
                upperWidth: self.upperLabelWidth,
                width: width,
                gap: Constants.labelGap
            )

            ZStack(alignment: Alignment.topLeading) {
                self.edgeLabel(self.timeText(range.lowerBound))
                    .onPreferenceChange(LabelWidthKey.self) { width in
                        self.lowerLabelWidth = width
                    }
                    .offset(x: offsets.lower)

                self.edgeLabel(self.timeText(range.upperBound))
                    .onPreferenceChange(LabelWidthKey.self) { width in
                        self.upperLabelWidth = width
                    }
                    .offset(x: offsets.upper)
            }
            .frame(width: width, height: Constants.labelHeight, alignment: Alignment.topLeading)
        } else {
            Color.clear.frame(height: Constants.labelHeight)
        }
    }

    /// Edge label that reports its width
    func edgeLabel(_ text: String) -> some View {
        return Text(verbatim: text)
            .font(self.theme.fonts.monospacedCaption)
            .foregroundColor(self.theme.colors.primaryText)
            .fixedSize()
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: LabelWidthKey.self, value: proxy.size.width)
                }
            )
    }

    /// Highlighted range segment with handles at the edges
    @ViewBuilder
    func brush(width: CGFloat, period: Range<Date>?) -> some View {
        if let range = self.activeRange,
           let period,
           let brush = ActivityStrip.Selection.brush(
               for: range,
               width: width,
               period: period,
               minimumWidth: Constants.minimumBrushWidth
           ) {
            let accent = self.theme.colors.accent

            ZStack(alignment: Alignment.leading) {
                RoundedRectangle(cornerRadius: Constants.brushCornerRadius)
                    .fill(accent.opacity(Constants.brushOpacity))
                    .frame(width: brush.upperBound - brush.lowerBound)
                    .offset(x: brush.lowerBound)

                self.handle(color: accent)
                    .offset(x: brush.lowerBound - Constants.handleWidth / 2)

                self.handle(color: accent)
                    .offset(x: brush.upperBound - Constants.handleWidth / 2)
            }
            .frame(width: width, alignment: Alignment.leading)
            .allowsHitTesting(false)
        }
    }

    /// Selection edge handle
    func handle(color: Color) -> some View {
        return Capsule()
            .fill(color)
            .frame(width: Constants.handleWidth, height: Constants.handleHeight)
    }
}

// MARK: - Bars and gesture

private extension ActivityStrip {
    /// Bars under the selection, the gesture selects and edits the range
    func bars(width: CGFloat, period: Range<Date>?) -> some View {
        let peak = max(self.buckets.map(\.total).max() ?? Int.zero, 1)

        return HStack(alignment: VerticalAlignment.bottom, spacing: Constants.barSpacing) {
            ForEach(self.buckets, id: \.from) { bucket in
                self.bar(for: bucket, peak: peak)
            }
        }
        .frame(width: width, height: Constants.barsHeight, alignment: Alignment.bottom)
        .overlay(self.brush(width: width, period: period))
        .contentShape(Rectangle())
        .gesture(self.gesture(width: width, period: period))
    }

    /// One bar: errors, warnings and the rest stacked, dimmer outside the range
    func bar(for bucket: LogSummary.Bucket, peak: Int) -> some View {
        let colors = self.theme.colors
        let total = Constants.barsHeight * CGFloat(bucket.total) / CGFloat(peak)
        let part = { (count: Int) -> CGFloat in
            guard bucket.total > Int.zero else {
                return CGFloat.zero
            }

            return total * CGFloat(count) / CGFloat(bucket.total)
        }
        // A bucket the range touches even with an edge stays bright
        let isDimmed = self.activeRange.map { range in
            return bucket.to <= range.lowerBound || bucket.from >= range.upperBound
        } ?? false

        return VStack(spacing: CGFloat.zero) {
            colors.levels.error.frame(height: part(bucket.errors))
            colors.levels.warning.frame(height: part(bucket.warnings))
            colors.accent.frame(height: part(bucket.total - bucket.errors - bucket.warnings))
        }
        .frame(maxWidth: CGFloat.infinity)
        .opacity(isDimmed ? Constants.dimmedOpacity : 1)
    }

    /// Gesture: tap selects a bucket, drag from an edge moves it, otherwise draws a new range
    func gesture(width: CGFloat, period: Range<Date>?) -> some Gesture {
        return DragGesture(minimumDistance: CGFloat.zero)
            .updating(self.$dragRange) { value, state, _ in
                state = self.isTap(value)
                    ? nil
                    : self.draggedRange(value, width: width, period: period)
            }
            .onEnded { value in
                guard self.isTap(value) else {
                    self.selection = self.draggedRange(value, width: width, period: period)
                    return
                }

                self.selection = ActivityStrip.Selection.range(
                    forTapAt: value.startLocation.x,
                    width: width,
                    buckets: self.buckets,
                    current: self.selection
                )
            }
    }

    /// Range under a drag: edits an edge if the finger grabbed one, otherwise a new range
    func draggedRange(
        _ value: DragGesture.Value,
        width: CGFloat,
        period: Range<Date>?
    ) -> Range<Date>? {
        guard let period else {
            return nil
        }

        let edge = ActivityStrip.Selection.edge(
            at: value.startLocation.x,
            width: width,
            period: period,
            selection: self.selection
        )

        guard let edge, let selection = self.selection else {
            return ActivityStrip.Selection.range(
                forDragFrom: value.startLocation.x,
                to: value.location.x,
                width: width,
                period: period
            )
        }

        return ActivityStrip.Selection.range(
            moving: edge,
            to: value.location.x,
            width: width,
            period: period,
            selection: selection
        )
    }

    /// A touch shorter than the threshold on both axes is a tap
    func isTap(_ value: DragGesture.Value) -> Bool {
        let distance = hypot(value.translation.width, value.translation.height)

        return distance < Constants.tapThreshold
    }
}

// MARK: - Scale

private extension ActivityStrip {
    /// Scale of evenly spaced time labels
    var scale: some View {
        let dates = self.scaleDates

        return HStack {
            ForEach(Array(dates.enumerated()), id: \.offset) { index, date in
                if index > Int.zero {
                    Spacer()
                }

                Text(verbatim: self.timeText(date))
            }
        }
        .font(self.theme.fonts.monospacedCaption)
        .foregroundColor(self.theme.colors.secondaryText)
        .frame(height: Constants.scaleHeight)
    }

    /// Scale label dates from the start of the first bucket to the end of the last
    var scaleDates: [Date] {
        guard let start = self.buckets.first?.from, let end = self.buckets.last?.to else {
            return []
        }

        let step = end.timeIntervalSince(start) / Double(Constants.scaleLabels - 1)

        return (0..<Constants.scaleLabels).map { index in
            return start.addingTimeInterval(step * Double(index))
        }
    }

    /// Label time, with a date if the strip is longer than a day
    @MainActor func timeText(_ date: Date) -> String {
        let end = self.buckets.last?.to ?? date
        let span = end.timeIntervalSince(self.buckets.first?.from ?? date)
        let formatter = TimeFormatter(date: date, timeZone: self.timeZone)

        return span >= Constants.day ? formatter.dateTime : formatter.time
    }

    /// Strip accessibility label with total counts
    var summaryLabel: String {
        let total = self.buckets.reduce(Int.zero) { return $0 + $1.total }
        let warnings = self.buckets.reduce(Int.zero) { return $0 + $1.warnings }
        let errors = self.buckets.reduce(Int.zero) { return $0 + $1.errors }

        return String(
            format: Strings.text(Constants.summaryKey),
            total,
            warnings,
            errors
        )
    }
}

/// Width of a selection edge label
private struct LabelWidthKey: PreferenceKey {
    /// The label is not measured yet
    static let defaultValue: CGFloat = .zero

    /// One label per key, the largest width wins
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Constants

private extension ActivityStrip {
    enum Constants {
        /// Strip accessibility label key
        static let summaryKey = "strip.summary"

        /// Spacing between the labels, bars and scale
        static let spacing: CGFloat = 6

        /// Height of the selected range label row
        static let labelHeight: CGFloat = 16

        /// Height of the scale row
        static let scaleHeight: CGFloat = 16

        /// Height of the bar area
        static let barsHeight: CGFloat = 56

        /// Gap between bars
        static let barSpacing: CGFloat = 1

        /// Opacity of bars outside the selected range
        static let dimmedOpacity = 0.3

        /// Minimum selection width so a short range stays visible
        static let minimumBrushWidth: CGFloat = 8

        /// Selection fill opacity
        static let brushOpacity = 0.18

        /// Selection corner radius
        static let brushCornerRadius: CGFloat = 6

        /// Edge handle width
        static let handleWidth: CGFloat = 4

        /// Edge handle height
        static let handleHeight: CGFloat = 22

        /// Minimum gap between edge labels
        static let labelGap: CGFloat = 6

        /// Offset in points below which a touch counts as a tap
        static let tapThreshold: CGFloat = 6

        /// Number of scale labels
        static let scaleLabels = 5

        /// Seconds in a day
        static let day: TimeInterval = 86_400
    }
}

// MARK: - Previews

#if DEBUG
struct ActivityStrip_Previews: PreviewProvider {
    /// Buckets for previews
    private static let buckets = (0..<24).map { index in
        let from = Date(timeIntervalSince1970: Double(index) * 60)

        return LogSummary.Bucket(
            from: from,
            to: from.addingTimeInterval(60),
            total: (index * 7) % 13 + 1,
            warnings: index % 3,
            errors: index % 5 == 0 ? 2 : 0
        )
    }

    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            ActivityStrip(
                buckets: ActivityStrip_Previews.buckets,
                selection: Binding.constant(
                    ActivityStrip_Previews.buckets[4].from
                        ..< ActivityStrip_Previews.buckets[9].to
                )
            )
            .padding()
            .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
