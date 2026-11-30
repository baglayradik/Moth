#if os(iOS)
import MothCore
import SwiftUI

/// "Time" sheet
struct TimeSheet: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Time zone of entry timestamps
    @Environment(\.mothTimeZone) private var timeZone

    /// Sheet dismissal
    @Environment(\.dismiss) private var dismiss

    /// Feed model whose range changes only on "Done"
    @ObservedObject private var model: FeedModel

    /// Range picked in the sheet before "Done"
    @State private var draft: Range<Date>?

    /// Current launch start for "Whole launch", nil means not read yet
    @State private var launchStart: Date?

    /// Bar period: current launch or the whole log
    @State private var scope = Scope.launch

    /// Current launch summary for the bar, nil means not read yet
    @State private var launchSummary: LogSummary?

    /// Quick range picked with a chip and the range computed at that moment
    @State private var quickChoice: (quick: QuickRange, range: Range<Date>)?

    /// Maximum sheet height
    private let maxHeight: CGFloat

    /// Creates the sheet with the feed's selected range and a maximum height
    init(model: FeedModel, maxHeight: CGFloat) {
        self.model = model
        self.maxHeight = maxHeight
        self._draft = State(initialValue: model.range)
    }

    /// Sheet content
    var body: some View {
        return VStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
            self.header

            GlassSegment(items: Scope.allCases, selection: self.$scope) { scope in
                return Strings.text(scope.titleKey)
            }

            VStack(alignment: HorizontalAlignment.leading, spacing: Constants.stripSpacing) {
                self.rangeRow
                ActivityStrip(buckets: self.buckets, selection: self.$draft)
            }
            .padding(Constants.stripPadding)
            .background(self.theme.colors.surface)
            .cornerRadius(Constants.stripCornerRadius)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Constants.chipSpacing) {
                    ForEach(QuickRange.allCases, id: \.self) { quick in
                        self.chip(quick)
                    }
                }
            }
        }
        .padding(.horizontal, Constants.horizontalPadding)
        .padding(.top, Constants.topPadding)
        .padding(.bottom, Constants.bottomPadding)
        .mothReportHeight()
        .frame(maxHeight: CGFloat.infinity, alignment: Alignment.top)
        .mothFittedDetent(extra: .zero, maxHeight: self.maxHeight)
        .mothSheetBackground(self.theme.colors.background)
        .task {
            await self.loadLaunchStart()
        }
        // The launch summary is reread on switching to launch and on every feed update
        .task(id: self.scope == Scope.launch ? self.model.summary : nil) {
            await self.loadLaunchSummaryIfNeeded()
        }
    }
}

// MARK: - Bar period

extension TimeSheet {
    /// What the activity bar shows
    enum Scope: CaseIterable {
        /// Current app launch
        case launch

        /// Whole log
        case all

        /// Picker title key
        var titleKey: String {
            switch self {
            case .launch:
                return Constants.launchScopeKey

            case .all:
                return Constants.allScopeKey
            }
        }
    }
}

// MARK: - Range

private extension TimeSheet {
    /// Bar intervals for the selected period
    var buckets: [LogSummary.Bucket] {
        switch self.scope {
        case .launch:
            return self.launchSummary?.buckets ?? []

        case .all:
            return self.model.summary?.buckets ?? []
        }
    }

    /// Selected range with duration and a reset button, a hint without a selection
    @ViewBuilder var rangeRow: some View {
        if let draft = self.draft {
            HStack(spacing: Constants.rangeSpacing) {
                Text(verbatim: self.rangeText(draft))
                    .font(self.theme.fonts.subheadline.weight(Font.Weight.semibold))
                    .foregroundColor(self.theme.colors.primaryText)
                    .lineLimit(Constants.rangeLineLimit)
                    .minimumScaleFactor(Constants.rangeScaleFactor)

                Spacer(minLength: .zero)

                Button {
                    self.draft = nil
                } label: {
                    Image(systemName: Constants.clearIcon)
                        .foregroundColor(self.theme.colors.secondaryText)
                }
                .accessibilityLabel(Text(verbatim: Strings.text(Constants.clearRangeKey)))
            }
        } else {
            Text(verbatim: Strings.text(Constants.hintKey))
                .font(self.theme.fonts.subheadline)
                .foregroundColor(self.theme.colors.secondaryText)
        }
    }

    /// "11:05:12 – 11:10:30 · 5 min", with dates if the range isn't within today
    func rangeText(_ range: Range<Date>) -> String {
        var calendar = Calendar.current
        calendar.timeZone = self.timeZone
        let isToday = calendar.isDateInToday(range.lowerBound)
            && calendar.isDate(range.lowerBound, inSameDayAs: range.upperBound)
        let lower = TimeFormatter(date: range.lowerBound, timeZone: self.timeZone)
        let upper = TimeFormatter(date: range.upperBound, timeZone: self.timeZone)
        let span = DurationFormatter(
            duration: range.upperBound.timeIntervalSince(range.lowerBound)
        ).span

        return String(
            format: Strings.text(Constants.rangeKey),
            isToday ? lower.time : lower.dateTime,
            isToday ? upper.time : upper.dateTime,
            span
        )
    }

    /// Reads the current launch summary when the bar shows the launch, shows errors in the feed
    func loadLaunchSummaryIfNeeded() async {
        guard self.scope == Scope.launch else {
            return
        }

        do {
            self.launchSummary = try await self.model.launchSummary()
        } catch {
            self.model.errorText = error.localizedDescription
        }
    }
}

// MARK: - Parts

private extension TimeSheet {
    /// "Reset" / "Time" / "Done" header
    var header: some View {
        return HStack {
            Button(Strings.text(Constants.resetKey)) {
                self.draft = nil
            }

            Spacer()

            Text(verbatim: Strings.text(Constants.titleKey))
                .font(self.theme.fonts.headline)
                .foregroundColor(self.theme.colors.primaryText)

            Spacer()

            Button {
                self.model.range = self.draft
                self.dismiss()
            } label: {
                Text(verbatim: Strings.text(Constants.doneKey))
                    .fontWeight(Font.Weight.semibold)
            }
        }
        .font(self.theme.fonts.body)
    }

    /// Quick range chip, selected if the sheet range matches its own
    func chip(_ quick: QuickRange) -> some View {
        let range = quick.range(latest: self.latest, launchStart: self.launchStart)

        // The chip is selected while the range is the one it gave, since "last 5 minutes" moves
        let isSelected = self.quickChoice?.quick == quick && self.quickChoice?.range == self.draft

        return FilterChip(
            title: quick.title,
            isSelected: self.draft != nil && isSelected,
            action: {
                self.draft = range
                self.quickChoice = range.map { range in return (quick, range) }
            }
        )
        .disabled(range == nil)
    }

    /// End of the newest summary interval, right after the newest entry
    var latest: Date? {
        return self.model.summary?.buckets.last?.to
    }

    /// Reads the current launch start, shows errors in the feed
    func loadLaunchStart() async {
        do {
            let start = try await self.model.currentLaunchStart()
            self.launchStart = start

            // A range started before the current launch shows only on the whole log bar
            if let start, let draft = self.draft, draft.lowerBound < start {
                self.scope = Scope.all
            }
        } catch {
            self.model.errorText = error.localizedDescription
        }
    }
}

// MARK: - Constants

private extension TimeSheet {
    enum Constants {
        /// "Reset" button key
        static let resetKey = "time.reset"

        /// Sheet title key
        static let titleKey = "feed.time"

        /// "Done" button key
        static let doneKey = "feed.done"

        /// "Launch" period key
        static let launchScopeKey = "time.scope.launch"

        /// "Whole log" period key
        static let allScopeKey = "time.scope.all"

        /// Hint key without a selected range
        static let hintKey = "time.hint"

        /// Selected range format key
        static let rangeKey = "time.range"

        /// Reset range accessibility label key
        static let clearRangeKey = "time.clearRange"

        /// Reset range icon
        static let clearIcon = "xmark.circle.fill"

        /// Spacing between the header, picker, bar and chips
        static let spacing: CGFloat = 14

        /// Spacing between the range caption and the bar
        static let stripSpacing: CGFloat = 10

        /// Spacing between the range caption and the reset button
        static let rangeSpacing: CGFloat = 8

        /// Single-line range caption
        static let rangeLineLimit = 1

        /// How much the range caption may shrink to fit the line
        static let rangeScaleFactor: CGFloat = 0.8

        /// Spacing between chips
        static let chipSpacing: CGFloat = 8

        /// Bar card inner padding
        static let stripPadding = EdgeInsets(top: 10, leading: 12, bottom: 8, trailing: 12)

        /// Bar card corner radius
        static let stripCornerRadius: CGFloat = 12

        /// Sheet side padding
        static let horizontalPadding: CGFloat = 16

        /// Sheet top padding below the grabber
        static let topPadding: CGFloat = 20

        /// Sheet bottom padding above the screen edge
        static let bottomPadding: CGFloat = 16
    }
}
#endif
