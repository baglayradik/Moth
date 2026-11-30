#if os(iOS)
import Foundation
import MothCore

/// Shared factories and waiting for MothUI tests
enum Fixtures {
    /// Creates a debug-level logger without receivers and with own settings, in memory by default
    static func makeMoth(
        suite: String,
        storage: Moth.Storage = Moth.Storage.inMemory(limit: Constants.storageLimit)
    ) -> Moth {
        let configuration = Moth.Configuration(
            storage: storage,
            minimumLevel: LogLevel.debug,
            masking: nil,
            sinks: [],
            settingsSuiteName: suite
        )

        return Moth(configuration: configuration)
    }

    /// Writes the given number of entries with the number in the message
    static func log(
        _ count: Int,
        into moth: Moth,
        level: LogLevel = LogLevel.info,
        prefix: String = Constants.messagePrefix
    ) {
        for index in 0..<count {
            moth.log(level: level, message: "\(prefix) \(index)")
        }
    }

    /// Polls the condition on main until it holds or the timeout expires
    @MainActor
    static func waitUntil(_ condition: () -> Bool) async throws -> Bool {
        let deadline = Date().addingTimeInterval(Constants.timeout)

        while condition() == false {
            guard Date() < deadline else {
                return false
            }

            try await Task.sleep(nanoseconds: Constants.pollInterval)
        }

        return true
    }
}

// MARK: - Constants

extension Fixtures {
    enum Constants {
        /// UserDefaults suite name prefix, the test UUID is appended
        static let suitePrefix = "MothUITests."

        /// In-memory storage limit, larger than any test
        static let storageLimit = 10_000

        /// Entry message prefix
        static let messagePrefix = "Entry"

        /// Model search and refresh delay in tests
        static let delay: TimeInterval = 0.01

        /// How long to wait for a result
        static let timeout: TimeInterval = 10

        /// Pause between state polls in nanoseconds
        static let pollInterval: UInt64 = 10_000_000
    }
}
#endif
