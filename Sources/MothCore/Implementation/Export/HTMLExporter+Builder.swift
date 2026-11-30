import Foundation

extension HTMLExporter {
    /// Builds the page while reading, entries go into the page data right away
    struct Builder {
        /// Number of entries on the page
        private(set) var entryCount = Int.zero

        /// Time zone of entry times on the page
        private let timeZone: TimeZone

        /// Number of entries per level
        private var levelCounts: [LogLevel: Int] = [:]

        /// Launches in order of their first entry
        private var launches: [Launch] = []

        /// Date of the first entry
        private var firstDate: Date?

        /// Date of the last entry
        private var lastDate: Date?

        /// Page template
        private let template: Template

        /// Finished part of the page
        private var data: Data

        /// Index in launches by launch ID
        private var launchIndexes: [UUID: Int] = [:]

        /// Encoder of entries in the JSONL format
        private let encoder = JSONEncoder.moth()

        /// Reads the template and starts the page up to the entry list
        /// - parameter slowThreshold: Slow request threshold in seconds
        /// - parameter timeZone: Time zone of entry times
        init(slowThreshold: TimeInterval, timeZone: TimeZone) throws {
            let template = try Template(
                language: HTMLExporter.Text.language,
                title: HTMLExporter.Text.title
            )

            let timeZoneIdentifier = try JSONEncoder.moth().encode(timeZone.identifier)
            let threshold = try JSONEncoder.moth().encode(slowThreshold)

            self.timeZone = timeZone
            self.template = template
            self.data = Data(template.head.utf8)
            self.data.append(Data(Constants.dataStart.utf8))
            self.data.append(HTMLExporter.scriptSafeJSON(threshold))
            self.data.append(Data(Constants.timeZoneStart.utf8))
            self.data.append(HTMLExporter.scriptSafeJSON(timeZoneIdentifier))
            self.data.append(Data(Constants.entriesStart.utf8))
        }

        /// Appends entries that follow the added ones from oldest to newest
        mutating func append(_ entries: [LogEntry]) {
            entries.forEach { entry in self.appendEntry(entry) }
        }

        /// Finishes the page with launches, the no-JavaScript summary and the template end
        /// - parameter launchEntries: Launch entries, ones of launches not on the page are skipped
        mutating func finish(launchEntries: [LogEntry]) throws -> Data {
            launchEntries.forEach { entry in self.applyLaunchEntry(entry) }

            let launches = try self.encoder.encode(self.launches)

            self.data.append(Data(Constants.launchesStart.utf8))
            self.data.append(HTMLExporter.scriptSafeJSON(launches))
            self.data.append(Data(Constants.dataEnd.utf8))
            self.data.append(Data(self.template.middle.utf8))
            self.data.append(Data(self.summaryHTML().utf8))
            self.data.append(Data(self.template.tail.utf8))

            return self.data
        }
    }

    /// App launch in the page data
    struct Launch: Encodable {
        /// Launch ID
        let id: UUID

        /// Date of the launch entry, without it the date of the launch's first entry
        var date: Date

        /// Info from the launch entry, nil when there is no launch entry
        var info: [String: String]?
    }
}

// MARK: - Entry

private extension HTMLExporter.Builder {
    /// Appends an entry to the data and counts it in totals, an entry without JSON is skipped
    mutating func appendEntry(_ entry: LogEntry) {
        guard let json = try? self.encoder.encode(entry) else {
            return
        }

        if self.entryCount > .zero {
            self.data.append(Data(Constants.separator.utf8))
        }

        self.data.append(HTMLExporter.scriptSafeJSON(json))
        self.entryCount += 1
        self.levelCounts[entry.level, default: .zero] += 1
        self.firstDate = self.firstDate ?? entry.date
        self.lastDate = entry.date

        if self.launchIndexes[entry.launchID] == nil {
            self.launchIndexes[entry.launchID] = self.launches.count
            self.launches.append(HTMLExporter.Launch(id: entry.launchID, date: entry.date))
        }

        self.applyLaunchEntry(entry)
    }

    /// Takes the launch date and info from a launch entry if they are not set yet
    mutating func applyLaunchEntry(_ entry: LogEntry) {
        guard
            LaunchInfo.isLaunchEntry(entry),
            let index = self.launchIndexes[entry.launchID],
            self.launches[index].info == nil
        else {
            return
        }

        self.launches[index].date = entry.date
        self.launches[index].info = LaunchInfo.info(of: entry) ?? [:]
    }
}

// MARK: - Summary without JavaScript

private extension HTMLExporter.Builder {
    /// Summary for the page without JavaScript with counts, versions, period and levels
    func summaryHTML() -> String {
        let locale = Locale(identifier: HTMLExporter.Text.language)
        let counts = String(
            format: HTMLExporter.Text.counts,
            self.entryCount.formatted(.number.locale(locale)),
            self.launches.count.formatted(.number.locale(locale))
        )

        let facts = [self.versionsText(), self.periodText()]
            .compactMap { fact in return fact }
            .joined(separator: Constants.factSeparator)

        let levels: [(String, LogLevel)] = [
            (HTMLExporter.Text.errors, .error),
            (HTMLExporter.Text.warnings, .warning),
            (HTMLExporter.Text.info, .info),
            (HTMLExporter.Text.debug, .debug),
        ]

        let titles = levels
            .map { level in
                return String(format: Constants.levelTitleFormat, HTMLExporter.escaped(level.0))
            }
            .joined()

        let values = levels
            .map { level in
                let count = self.levelCounts[level.1] ?? .zero

                return String(
                    format: Constants.levelCountFormat,
                    count.formatted(.number.locale(locale))
                )
            }
            .joined()

        return String(
            format: Constants.summaryFormat,
            HTMLExporter.escaped(counts),
            HTMLExporter.escaped(facts),
            titles,
            values,
            HTMLExporter.escaped(HTMLExporter.Text.openInBrowser)
        )
    }

    /// App versions across launches without repeats, for example App 1.2 (45) → 1.3 (46)
    func versionsText() -> String? {
        var versions: [String] = []

        for launch in self.launches {
            guard let version = launch.info?[LaunchInfo.appVersionKey] else {
                continue
            }

            let build = launch.info?[LaunchInfo.buildKey].map { build in
                return String(format: Constants.buildFormat, build)
            }

            let text = version + (build ?? String())

            if versions.last != text {
                versions.append(text)
            }
        }

        guard versions.isEmpty == false else {
            return nil
        }

        return HTMLExporter.Text.app + Constants.appSeparator
            + versions.joined(separator: Constants.versionSeparator)
    }

    /// Entry period in the device time zone
    func periodText() -> String? {
        guard let first = self.firstDate, let last = self.lastDate else {
            return nil
        }

        let formatter = DateIntervalFormatter()
        formatter.locale = Locale(identifier: HTMLExporter.Text.language)
        formatter.timeZone = self.timeZone
        formatter.dateStyle = .medium
        formatter.timeStyle = .short

        return formatter.string(from: first, to: last)
    }
}

// MARK: - Constants

private extension HTMLExporter.Builder {
    enum Constants {
        /// Start of the page data up to the slow request threshold
        static let dataStart = "{\"format\":\"moth-export\",\"version\":1,\"slowThreshold\":"

        /// Part of the page data between the threshold and the time zone
        static let timeZoneStart = ",\"timeZone\":"

        /// Start of the entry list
        static let entriesStart = ",\"entries\":["

        /// Entry separator
        static let separator = ","

        /// End of the entry list and start of the launch list
        static let launchesStart = "],\"launches\":"

        /// End of the page data
        static let dataEnd = "}"

        /// Separator of facts in the summary line
        static let factSeparator = " · "

        /// Separator between the label and the versions
        static let appSeparator = " "

        /// Separator of versions from different launches
        static let versionSeparator = " → "

        /// Build number after the version
        static let buildFormat = " (%@)"

        /// Level title in the summary list
        static let levelTitleFormat = "<dt>%@</dt>"

        /// Level count in the summary list
        static let levelCountFormat = "<dd>%@</dd>"

        /// Summary markup with counts, facts, level list and the hint to open a browser
        static let summaryFormat = """
            <div class="nojs"><h2>%@</h2><p>%@</p><dl>%@%@</dl><p>%@</p></div>
            """
    }
}
