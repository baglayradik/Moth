import Foundation

/// Limits on how long log entries are kept
public struct LogRetention: Hashable, Sendable {
    /// Default limits: entries up to 7 days old and a database up to 50 MB
    public static let defaultLimits = LogRetention(
        maxAge: .days(Constants.defaultDays),
        maxSize: .megabytes(Constants.defaultMegabytes)
    )

    /// Maximum age of an entry
    public let maxAge: Age?

    /// Maximum size of the stored log
    public let maxSize: Size?

    /// Creates retention limits, for example `.days(7)` and `.megabytes(50)`
    public init(maxAge: Age? = nil, maxSize: Size? = nil) {
        self.maxAge = maxAge
        self.maxSize = maxSize
    }
}

// MARK: - Age

extension LogRetention {
    /// How long an entry is kept
    public struct Age: Hashable, Sendable {
        /// Age in seconds
        public let seconds: TimeInterval

        /// Age in seconds
        public static func seconds(_ value: TimeInterval) -> Age {
            return Age(seconds: value)
        }

        /// Age in days
        public static func days(_ value: Int) -> Age {
            return Age(seconds: TimeInterval(value) * Constants.secondsInDay)
        }
    }
}

// MARK: - Size

extension LogRetention {
    /// How large the stored log may grow
    public struct Size: Hashable, Sendable {
        /// Size in bytes
        public let bytes: Int

        /// Size in kilobytes
        public static func kilobytes(_ value: Int) -> Size {
            return Size.bytes(value, times: Constants.bytesInKilobyte)
        }

        /// Size in megabytes
        public static func megabytes(_ value: Int) -> Size {
            return Size.bytes(value, times: Constants.bytesInMegabyte)
        }

        /// Size in bytes
        public static func bytes(_ value: Int) -> Size {
            return Size(bytes: value)
        }

        /// Multiplies without overflow, a huge value is capped at the maximum
        private static func bytes(_ value: Int, times unit: Int) -> Size {
            let product = value.multipliedReportingOverflow(by: unit)

            return Size(bytes: product.overflow ? Int.max : product.partialValue)
        }
    }
}

// MARK: - Constants

private extension LogRetention {
    enum Constants {
        /// Default retention period in days
        static let defaultDays = 7

        /// Default database size in megabytes
        static let defaultMegabytes = 50

        /// Seconds in a day
        static let secondsInDay: TimeInterval = 86_400

        /// Bytes in a kilobyte
        static let bytesInKilobyte = 1024

        /// Bytes in a megabyte
        static let bytesInMegabyte = 1024 * 1024
    }
}
