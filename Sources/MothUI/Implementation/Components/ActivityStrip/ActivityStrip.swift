#if os(iOS)
import MothCore
import SwiftUI

/// Полоса активности: столбики по интервалам, выделение с ручками, подписи краёв и шкала времени
struct ActivityStrip: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Часовой пояс времени записей
    @Environment(\.mothTimeZone) private var timeZone

    /// Интервалы от старых записей к новым
    private let buckets: [LogSummary.Bucket]

    /// Диапазон, который рисует жест в данный момент, сам сбрасывается при отмене жеста
    @GestureState private var dragRange: Range<Date>?

    /// Выбранный диапазон, края – точное время, а не границы интервалов
    @Binding private var selection: Range<Date>?

    /// Ширина подписи начала диапазона, нужна, чтобы подписи не налезали друг на друга
    @State private var lowerLabelWidth: CGFloat = .zero

    /// Ширина подписи конца диапазона
    @State private var upperLabelWidth: CGFloat = .zero

    /// Создаёт полосу по интервалам и привязке к выбранному диапазону
    init(buckets: [LogSummary.Bucket], selection: Binding<Range<Date>?>) {
        self.buckets = buckets
        self._selection = selection
    }

    /// Содержимое полосы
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

// MARK: - Выделение

private extension ActivityStrip {
    /// Диапазон, который сейчас виден: тянущийся жестом или выбранный
    var activeRange: Range<Date>? {
        return self.dragRange ?? self.selection
    }

    /// Время начала и конца диапазона над его краями, не выходят за полосу и не налезают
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

    /// Подпись края, сообщает свою ширину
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

    /// Подсвеченный отрезок диапазона с ручками на краях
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

    /// Ручка края выделения
    func handle(color: Color) -> some View {
        return Capsule()
            .fill(color)
            .frame(width: Constants.handleWidth, height: Constants.handleHeight)
    }
}

// MARK: - Столбики и жест

private extension ActivityStrip {
    /// Столбики под выделением, жест выбирает и правит диапазон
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

    /// Один столбик: ошибки, предупреждения и остальное друг над другом, вне диапазона бледнее
    func bar(for bucket: LogSummary.Bucket, peak: Int) -> some View {
        let colors = self.theme.colors
        let total = Constants.barsHeight * CGFloat(bucket.total) / CGFloat(peak)
        let part = { (count: Int) -> CGFloat in
            guard bucket.total > Int.zero else {
                return CGFloat.zero
            }

            return total * CGFloat(count) / CGFloat(bucket.total)
        }
        // Интервал, который диапазон задевает хотя бы краем, остаётся ярким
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

    /// Жест: тап – интервал столбика, протяжка от края – правка края, иначе – новый диапазон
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

    /// Диапазон под протяжкой: правка края, если палец взялся за край, иначе новый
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

    /// Касание короче порога по обеим осям – это тап
    func isTap(_ value: DragGesture.Value) -> Bool {
        let distance = hypot(value.translation.width, value.translation.height)

        return distance < Constants.tapThreshold
    }
}

// MARK: - Шкала

private extension ActivityStrip {
    /// Шкала из равноотстоящих меток времени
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

    /// Даты меток шкалы от начала первого интервала до конца последнего
    var scaleDates: [Date] {
        guard let start = self.buckets.first?.from, let end = self.buckets.last?.to else {
            return []
        }

        let step = end.timeIntervalSince(start) / Double(Constants.scaleLabels - 1)

        return (0..<Constants.scaleLabels).map { index in
            return start.addingTimeInterval(step * Double(index))
        }
    }

    /// Время метки, с датой если полоса длиннее суток
    @MainActor func timeText(_ date: Date) -> String {
        let end = self.buckets.last?.to ?? date
        let span = end.timeIntervalSince(self.buckets.first?.from ?? date)
        let formatter = TimeFormatter(date: date, timeZone: self.timeZone)

        return span >= Constants.day ? formatter.dateTime : formatter.time
    }

    /// Озвучка полосы с общими счётчиками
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

/// Ширина подписи края выделения
private struct LabelWidthKey: PreferenceKey {
    /// Подпись ещё не измерена
    static let defaultValue: CGFloat = .zero

    /// Подпись одна на ключ, берётся наибольшая ширина
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Константы

private extension ActivityStrip {
    enum Constants {
        /// Ключ озвучки полосы
        static let summaryKey = "strip.summary"

        /// Расстояние между подписями, столбиками и шкалой
        static let spacing: CGFloat = 6

        /// Высота ряда подписей выбранного диапазона
        static let labelHeight: CGFloat = 16

        /// Высота ряда шкалы
        static let scaleHeight: CGFloat = 16

        /// Высота области столбиков
        static let barsHeight: CGFloat = 56

        /// Зазор между столбиками
        static let barSpacing: CGFloat = 1

        /// Прозрачность столбиков вне выбранного диапазона
        static let dimmedOpacity = 0.3

        /// Наименьшая ширина выделения, чтобы короткий диапазон был виден
        static let minimumBrushWidth: CGFloat = 8

        /// Прозрачность заливки выделения
        static let brushOpacity = 0.18

        /// Скругление выделения
        static let brushCornerRadius: CGFloat = 6

        /// Ширина ручки края
        static let handleWidth: CGFloat = 4

        /// Высота ручки края
        static let handleHeight: CGFloat = 22

        /// Наименьший зазор между подписями краёв
        static let labelGap: CGFloat = 6

        /// Смещение в пунктах, короче которого касание считается тапом
        static let tapThreshold: CGFloat = 6

        /// Число меток шкалы
        static let scaleLabels = 5

        /// Секунд в сутках
        static let day: TimeInterval = 86_400
    }
}

// MARK: - Превью

#if DEBUG
struct ActivityStrip_Previews: PreviewProvider {
    /// Интервалы для превью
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
