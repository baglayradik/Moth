import Foundation
import Testing
@testable import MothCore

/// Tests of retention limit units
struct LogRetentionTests {
    /// Days convert to seconds
    @Test("Age of 3 days is 259 200 seconds")
    func daysAreConvertedToSeconds() {
        #expect(LogRetention.Age.days(3).seconds == 259_200)
        #expect(LogRetention.Age.seconds(90).seconds == 90)
    }

    /// Kilobytes and megabytes convert to bytes
    @Test("Size of 512 KB is 524 288 bytes and 50 MB is 52 428 800 bytes")
    func sizesAreConvertedToBytes() {
        #expect(LogRetention.Size.kilobytes(512).bytes == 524_288)
        #expect(LogRetention.Size.megabytes(50).bytes == 52_428_800)
    }

    /// Huge size does not overflow but caps at the maximum
    @Test("Huge size saturates instead of overflowing")
    func hugeSizeSaturates() {
        #expect(LogRetention.Size.megabytes(Int.max).bytes == Int.max)
    }

    /// Default limits are 7 days and 50 MB
    @Test("Default limits are 7 days and 50 MB")
    func defaultLimitsAreSevenDaysAndFiftyMegabytes() {
        #expect(
            LogRetention.defaultLimits == LogRetention(maxAge: .days(7), maxSize: .megabytes(50))
        )
    }
}
