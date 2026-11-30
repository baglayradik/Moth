#if os(iOS)
import Foundation
import MothCore

extension LogRow {
    /// Feed card content
    struct Props: Equatable {
        /// Request path or entry message
        let title: String

        /// Entry category, the start of the subtitle
        let category: LogCategory

        /// Request host after the category, nil for a regular entry
        let subtitle: String?

        /// Level badge under the time, only for warnings and errors
        let level: LogRow.Badges.Item?

        /// Request badges: outcome, method and duration, empty for a regular entry
        let badges: [LogRow.Badges.Item]

        /// Builds the card from the entry, slow request threshold and language, nil means system
        nonisolated static func make(
            entry: LogEntry,
            slowThreshold: TimeInterval,
            locale: Locale? = nil
        ) -> LogRow.Props {
            guard let record = entry.network else {
                return LogRow.Props(
                    title: entry.message,
                    category: entry.category,
                    subtitle: nil,
                    level: LogRow.Props.levelBadge(of: entry.level),
                    badges: []
                )
            }

            return LogRow.Props(
                title: LogRow.Props.title(of: record),
                category: entry.category,
                subtitle: LogRow.Props.subtitle(of: record),
                level: LogRow.Props.levelBadge(of: entry.level),
                badges: LogRow.Props.badges(
                    of: record,
                    slowThreshold: slowThreshold,
                    locale: locale
                )
            )
        }
    }
}

// MARK: - Helpers

extension LogRow.Props {
    /// Request path with query, "/" if there is no path, the address itself if it is invalid
    nonisolated static func title(of record: NetworkRecord) -> String {
        guard let url = URL(string: record.request.url) else {
            return record.request.url
        }

        let path = url.path.isEmpty ? Constants.root : url.path

        guard let query = url.query, query.isEmpty == false else {
            return path
        }

        return path + Constants.querySeparator + query
    }
}

private extension LogRow.Props {
    /// Warning or error badge, debug and info have none since most entries are such
    nonisolated static func levelBadge(of level: LogLevel) -> LogRow.Badges.Item? {
        switch level {
        case .debug, .info:
            return nil

        case .warning, .error:
            return LogRow.Badges.Item(
                text: LevelFormatter(level: level).title,
                tone: LogRow.Badges.Tone.level(level),
                monospaced: false
            )
        }
    }

    /// Request host, the whole address if the host is empty
    nonisolated static func subtitle(of record: NetworkRecord) -> String {
        guard let host = URL(string: record.request.url)?.host, host.isEmpty == false else {
            return record.request.url
        }

        return host
    }

    /// Request outcome, method and duration
    nonisolated static func badges(
        of record: NetworkRecord,
        slowThreshold: TimeInterval,
        locale: Locale?
    ) -> [LogRow.Badges.Item] {
        var badges = [
            LogRow.Badges.Item(
                text: StatusFormatter(status: record.status, locale: locale).title,
                tone: LogRow.Props.outcomeTone(of: record),
                monospaced: false
            )
        ]

        if record.request.method.isEmpty == false {
            badges.append(
                LogRow.Badges.Item(
                    text: record.request.method,
                    tone: LogRow.Badges.Tone.neutral,
                    monospaced: true
                )
            )
        }

        if let duration = record.duration {
            badges.append(
                LogRow.Badges.Item(
                    text: DurationFormatter(duration: duration, locale: locale).short,
                    tone: LogRow.Props.durationTone(duration, slowThreshold: slowThreshold),
                    monospaced: false
                )
            )
        }

        return badges
    }

    /// Outcome tone matches the core status level
    nonisolated static func outcomeTone(of record: NetworkRecord) -> LogRow.Badges.Tone {
        switch record.status.level {
        case .debug:
            return LogRow.Badges.Tone.neutral

        case .info:
            return LogRow.Badges.Tone.success

        case .warning:
            return LogRow.Badges.Tone.warning

        case .error:
            return LogRow.Badges.Tone.error
        }
    }

    /// Duration tone: warning from the threshold, error from three thresholds
    nonisolated static func durationTone(
        _ duration: TimeInterval,
        slowThreshold: TimeInterval
    ) -> LogRow.Badges.Tone {
        if duration >= slowThreshold * Constants.errorMultiplier {
            return LogRow.Badges.Tone.error
        }

        if duration >= slowThreshold {
            return LogRow.Badges.Tone.warning
        }

        return LogRow.Badges.Tone.neutral
    }
}

// MARK: - Constants

private extension LogRow.Props {
    enum Constants {
        /// Request title without a path
        static let root = "/"

        /// Separator between the path and the query
        static let querySeparator = "?"

        /// How many thresholds make the duration an error
        static let errorMultiplier = 3.0
    }
}
#endif
