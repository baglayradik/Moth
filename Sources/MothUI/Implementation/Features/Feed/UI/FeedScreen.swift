#if os(iOS)
import MothCore
import SwiftUI

/// Feed screen
struct FeedScreen: View {
    /// Theme from the environment
    @Environment(\.mothTheme) var theme

    /// Time zone of entry timestamps
    @Environment(\.mothTimeZone) var timeZone

    /// Feed model
    @ObservedObject var model: FeedModel

    /// Model that exports the log to a file
    @StateObject var exportModel: ExportModel

    /// Whether the clear log confirmation is shown
    @State var isClearConfirmationPresented = false

    /// Whether the settings screen is open
    @State var isSettingsPresented = false


    /// File shown in the share sheet
    @State var sharedURL: URL?

    /// Whether the "Share" sheet is shown
    @State var isSharePresented = false

    /// Export alert title, the alert is shown while it is set
    @State var shareAlertTitle: String?

    /// Export alert message, nil means title only
    @State var shareAlertMessage: String?

    /// Whether the feed is scrolling, including deceleration after the finger lifts
    @State var isScrolling = false

    /// Delayed reset of the scrolling flag, restarted on every feed offset change
    @State var scrollIdleTask: Task<Void, Never>?

    /// Open filter or time sheet
    @State var activeSheet: Sheet?

    /// Feed screen height used for the maximum sheet height
    @State var screenHeight: CGFloat = .zero

    /// Close button closure, nil means no button
    let onDone: (() -> Void)?

    /// Creates the screen from the feed model
    init(model: FeedModel, onDone: (() -> Void)? = nil) {
        self.model = model
        self.onDone = onDone
        self._exportModel = StateObject(wrappedValue: ExportModel(store: model.store))
    }

    /// Screen content
    var body: some View {
        return self.list
            .mothReportHeight()
            .mothOnHeightChange { height in
                self.screenHeight = height
            }
            .background(self.theme.colors.background.ignoresSafeArea())
            .safeAreaInset(edge: VerticalEdge.bottom) {
                self.bottomBar
            }
            .mothNavigationDestination(isPresented: self.$isSettingsPresented) {
                SettingsScreen(store: self.model.store, timeZone: self.timeZoneBinding)
            }
            .navigationTitle(Text(verbatim: Strings.text(Constants.titleKey)))
            .navigationBarTitleDisplayMode(NavigationBarItem.TitleDisplayMode.inline)
            .toolbar {
                ToolbarItem(placement: ToolbarItemPlacement.cancellationAction) {
                    self.closeButton
                }

                ToolbarItem(placement: ToolbarItemPlacement.primaryAction) {
                    self.shareMenu
                }
            }
            // The sheet is attached to the screen, not the feed, so new entries don't dismiss it
            .sheet(item: self.$activeSheet) { sheet in
                self.sheetContent(sheet)
                    .mothTheme(self.theme)
                    .environment(\.mothTimeZone, self.timeZone)
            }
            .sheet(isPresented: self.$isSharePresented) {
                if let url = self.sharedURL {
                    ShareActivityView(items: [url])
                }
            }
            .alert(
                self.shareAlertTitle ?? String(),
                isPresented: self.isShareAlertPresented
            ) {
                Button(Strings.text(Constants.okKey)) {}
            } message: {
                if let message = self.shareAlertMessage {
                    Text(verbatim: message)
                }
            }
            .alert(
                Strings.text(Constants.clearTitleKey),
                isPresented: self.$isClearConfirmationPresented
            ) {
                Button(Strings.text(Constants.cancelKey), role: ButtonRole.cancel) {}

                Button(Strings.text(Constants.clearActionKey), role: ButtonRole.destructive) {
                    self.clearJournal()
                }
            } message: {
                Text(verbatim: Strings.text(Constants.clearConfirmKey))
            }
            .onAppear {
                self.model.setVisible(true)
            }
            .onDisappear {
                self.model.setVisible(false)
            }
    }
}

// MARK: - Sheets

extension FeedScreen {
    /// Feed sheet
    enum Sheet: Identifiable, Hashable {
        /// Level or category sheet
        case filter(FilterSheet.Kind)

        /// Time sheet
        case time

        /// Identifier for presenting the sheet
        var id: Sheet {
            return self
        }
    }
}

private extension FeedScreen {
    /// Time zone binding for settings, setting it saves the zone in the logger
    var timeZoneBinding: Binding<TimeZone> {
        return Binding(
            get: { return self.model.timeZone },
            set: { timeZone in self.model.setTimeZone(timeZone) }
        )
    }

    /// Content of the open sheet
    @ViewBuilder
    func sheetContent(_ sheet: Sheet) -> some View {
        switch sheet {
        case let .filter(kind):
            FilterSheet(model: self.model, kind: kind, maxHeight: self.sheetMaxHeight)

        case .time:
            TimeSheet(model: self.model, maxHeight: self.sheetMaxHeight)
        }
    }
}

// MARK: - Feed

private extension FeedScreen {
    /// Scrollable feed with the top marker, chips, banner, entries and new entries pill
    var list: some View {
        return ScrollViewReader { proxy in
            self.trackingTop(
                ScrollView {
                    // In a lazy stack the marker offset resets and isn't reported on return
                    VStack(spacing: .zero) {
                        self.topMarker

                        LazyVStack(
                            alignment: HorizontalAlignment.leading,
                            spacing: Constants.cardSpacing
                        ) {
                            self.filterBar
                            self.banner
                            self.rows
                        }
                        .padding(.bottom, Constants.listBottomPadding)
                    }
                }
                .mothDismissesKeyboardOnScroll(),
                proxy: proxy
            )
            .alert(
                Strings.text(Constants.errorKey),
                isPresented: self.isErrorPresented
            ) {
                Button(Strings.text(Constants.okKey)) {}
            } message: {
                Text(verbatim: self.model.errorText ?? String())
            }
        }
    }

    /// Launch sections with cards, empty state and loading indicator
    @ViewBuilder var rows: some View {
        if self.model.items.isEmpty && self.model.isLoading == false {
            Text(verbatim: Strings.text(Constants.emptyKey))
                .font(self.theme.fonts.body)
                .foregroundColor(self.theme.colors.secondaryText)
                .frame(maxWidth: CGFloat.infinity)
                .padding(.top, Constants.emptyTopPadding)
        }

        let separators = self.model.separators

        let slowThreshold = self.model.store.slowRequestThreshold

        ForEach(self.model.items) { entry in
            // One view per entry, otherwise the lazy stack walks all entries on every update
            VStack(alignment: HorizontalAlignment.leading, spacing: Constants.cardSpacing) {
                if let separator = separators[entry.id] {
                    self.sectionHeader(separator)
                }

                NavigationLink(
                    destination: DetailScreen(
                        entry: entry,
                        launch: self.model.launches[entry.launchID],
                        slowThreshold: slowThreshold
                    )
                ) {
                    LogRow(entry: entry, slowThreshold: slowThreshold)
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.horizontal, Constants.cardInset)
                .onAppear {
                    Task {
                        await self.model.loadMoreIfNeeded(after: entry)
                    }
                }
            }
        }

        if self.model.isLoading {
            ProgressView()
                .frame(maxWidth: CGFloat.infinity)
                .padding(.top, Constants.cardSpacing)
        }
    }

    /// Section header: "Launch version (build)" and a gray date, only the date without a version
    func sectionHeader(_ separator: FeedModel.LaunchSeparator) -> some View {
        let date = TimeFormatter(date: separator.date, timeZone: self.timeZone).dateShortTime
        let titleFont = self.theme.fonts.title.weight(Font.Weight.bold)
        let title = separator.version.map { version in
            return Text(verbatim: String(format: Strings.text(Constants.launchKey), version))
                .font(titleFont)
                .foregroundColor(self.theme.colors.primaryText)
                + Text(verbatim: Constants.headerGap)
                + Text(verbatim: date)
                .font(self.theme.fonts.subheadline.weight(Font.Weight.medium))
                .foregroundColor(self.theme.colors.secondaryText)
        } ?? Text(verbatim: date)
            .font(titleFont)
            .foregroundColor(self.theme.colors.primaryText)

        return title
            .padding(.horizontal, Constants.headerInset)
            .padding(.top, Constants.headerTopPadding)
            .padding(.bottom, Constants.headerBottomPadding)
            .accessibilityAddTraits(AccessibilityTraits.isHeader)
    }
}

// MARK: - Error alert

private extension FeedScreen {
    /// Feed error alert presentation binding, dismissing it clears the error
    var isErrorPresented: Binding<Bool> {
        return Binding(
            get: { return self.model.errorText != nil },
            set: { isPresented in
                if isPresented == false {
                    self.model.errorText = nil
                }
            }
        )
    }
}

// MARK: - Sheets

private extension FeedScreen {
    /// Maximum sheet height as a fraction of screen height, content scrolls beyond it
    var sheetMaxHeight: CGFloat {
        return self.screenHeight * Constants.sheetHeightRatio
    }
}

// MARK: - Keyboard

private extension View {
    /// Scrolling dismisses the search keyboard at once on iOS 16 and later, as usual on iOS 15
    @ViewBuilder
    func mothDismissesKeyboardOnScroll() -> some View {
        if #available(iOS 16, *) {
            self.scrollDismissesKeyboard(ScrollDismissesKeyboardMode.immediately)
        } else {
            self
        }
    }
}

// MARK: - Constants

private extension FeedScreen {
    enum Constants {
        /// Fraction of screen height the sheet won't grow beyond
        static let sheetHeightRatio: CGFloat = 0.6

        /// Navigation bar title key
        static let titleKey = "feed.title"

        /// Launch section title with version key
        static let launchKey = "feed.launch"

        /// Empty state key
        static let emptyKey = "feed.empty"

        /// Feed error alert title key
        static let errorKey = "feed.error"

        /// Alert dismiss button key
        static let okKey = "feed.share.ok"

        /// Clear confirmation message key
        static let clearConfirmKey = "feed.clear.confirm"

        /// Clear log confirmation title key
        static let clearTitleKey = "feed.clear.title"

        /// Confirmation cancel button key
        static let cancelKey = "alert.cancel"

        /// Confirmation clear button key
        static let clearActionKey = "alert.clear"

        /// Spacing between cards
        static let cardSpacing: CGFloat = 6

        /// Card side margins
        static let cardInset: CGFloat = 16

        /// Section header side margins
        static let headerInset: CGFloat = 20

        /// Section header top padding
        static let headerTopPadding: CGFloat = 10

        /// Section header bottom padding, 10 together with card spacing
        static let headerBottomPadding: CGFloat = 4

        /// Gap between the section header and the date
        static let headerGap = "  "

        /// Feed bottom padding above the bottom bar
        static let listBottomPadding: CGFloat = 12

        /// Empty state top padding
        static let emptyTopPadding: CGFloat = 48
    }
}
#endif
