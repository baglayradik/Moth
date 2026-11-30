#if os(iOS)
import MothCore
import SwiftUI

/// Entry card
struct DetailScreen: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Time zone of entry timestamps
    @Environment(\.mothTimeZone) private var timeZone

    /// Displayed entry
    private let entry: LogEntry

    /// Launch in which the entry was created
    private let launch: LogLaunch?

    /// Slow request threshold in seconds
    private let slowThreshold: TimeInterval

    /// Creates the entry card, highlighting the header duration by the threshold
    init(entry: LogEntry, launch: LogLaunch?, slowThreshold: TimeInterval) {
        self.entry = entry
        self.launch = launch
        self.slowThreshold = slowThreshold
    }

    /// Screen content
    var body: some View {
        let titleKey = self.entry.network == nil ? Constants.titleKey : Constants.requestTitleKey

        return ScrollView {
            VStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
                DetailHeader(entry: self.entry, slowThreshold: self.slowThreshold)

                if let record = self.entry.network {
                    NetworkDetailView(record: record)
                } else if let payload = self.entry.payload {
                    SectionCard(
                        title: Strings.text(Constants.payloadKey),
                        copyText: { return JSONView.text(of: payload.value) }
                    ) {
                        JSONView(value: payload.value)
                    }
                }

                SectionCard(title: Strings.text(Constants.detailsKey)) {
                    SectionRows(items: self.details) { row in
                        KeyValueRow(key: row.key, value: row.value)
                    }
                }
            }
            .padding(.horizontal, Constants.horizontalInset)
            .padding(.top, Constants.topInset)
            .padding(.bottom, Constants.bottomInset)
        }
        .background(self.theme.colors.background.ignoresSafeArea())
        .navigationTitle(Text(verbatim: Strings.text(titleKey)))
        .navigationBarTitleDisplayMode(NavigationBarItem.TitleDisplayMode.inline)
    }
}

// MARK: - Blocks

private extension DetailScreen {
    /// Row of the "Details" card
    struct DetailRow {
        /// Title
        let key: String

        /// Value
        let value: String
    }

    /// "Details" rows: launch and source for a request, time, launch, file, function for an entry
    var details: [DetailRow] {
        let source = self.entry.source
        let launch = self.launch.map { launch in
            return DetailRow(
                key: Strings.text(Constants.launchKey),
                value: DetailText.launch(launch, timeZone: self.timeZone)
            )
        }
        let file = DetailText.source(source)

        guard self.entry.network == nil else {
            let sourceRow = DetailRow(
                key: Strings.text(Constants.sourceKey),
                value: file
            )

            return [launch, sourceRow].compactMap { row in return row }
        }

        let rows = [
            DetailRow(
                key: Strings.text(Constants.timeKey),
                value: DetailText.fullDate(self.entry.date, timeZone: self.timeZone)
            ),
            launch,
            DetailRow(key: Strings.text(Constants.fileKey), value: file),
            DetailRow(
                key: Strings.text(Constants.functionKey),
                value: source.function
            ),
        ]

        return rows.compactMap { row in return row }
    }
}

// MARK: - Constants

private extension DetailScreen {
    enum Constants {
        /// Regular entry screen title key
        static let titleKey = "entry.title"

        /// Request screen title key
        static let requestTitleKey = "entry.request"

        /// Launch key
        static let launchKey = "entry.launch"

        /// Source key
        static let sourceKey = "entry.source"

        /// Payload key
        static let payloadKey = "entry.payload"

        /// Details key
        static let detailsKey = "entry.details"

        /// Time key
        static let timeKey = "entry.time"

        /// File key
        static let fileKey = "entry.file"

        /// Function key
        static let functionKey = "entry.function"

        /// Spacing between cards
        static let spacing: CGFloat = 12

        /// Screen edge margins
        static let horizontalInset: CGFloat = 16

        /// Header offset from the navigation bar
        static let topInset: CGFloat = 8

        /// Bottom offset of the last card
        static let bottomInset: CGFloat = 16
    }
}
#endif
