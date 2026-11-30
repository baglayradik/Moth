#if os(iOS)
import Foundation
import MothCore

// MARK: - Launch separators

extension FeedModel {
    /// Launch section header: version with build and launch date
    struct LaunchSeparator: Equatable {
        /// Version and build, nil if the launch is unknown or has no version
        let version: String?

        /// Launch entry date, or the section's first entry date for an unknown launch
        let date: Date
    }

    /// Launch separators keyed by the ID of the entry they precede
    static func launchSeparators(
        in items: [LogEntry],
        launches: [UUID: LogLaunch]
    ) -> [UUID: LaunchSeparator] {
        var separators: [UUID: LaunchSeparator] = [:]

        for (index, entry) in items.enumerated() {
            guard index == .zero || items[index - 1].launchID != entry.launchID else {
                continue
            }

            let launch = launches[entry.launchID]

            separators[entry.id] = LaunchSeparator(
                version: FeedModel.version(of: launch),
                date: launch?.date ?? entry.date
            )
        }

        return separators
    }
}

// MARK: - Launch version

extension FeedModel {
    /// Launch version and build, nil if the launch is unknown or has neither
    nonisolated static func version(of launch: LogLaunch?) -> String? {
        let build = launch?.build.map { build in return "(\(build))" }
        let parts = [launch?.appVersion, build].compactMap { part in return part }

        guard parts.isEmpty == false else {
            return nil
        }

        return parts.joined(separator: Constants.titleSeparator)
    }
}

// MARK: - Constants

private extension FeedModel {
    enum Constants {
        /// Separator between version and build in the launch header
        static let titleSeparator = " "
    }
}
#endif
