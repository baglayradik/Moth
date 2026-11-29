extension Moth {
    /// Rules for hiding personal data in entries
    public struct Masking: Hashable, Sendable {
        /// Authorization headers masked by default
        public static let defaultHeaders: Set<String> = ["authorization", "cookie", "set-cookie"]

        /// Keys of metadata, query, form and JSON fields whose values are masked, case-insensitive
        public let keys: Set<String>

        /// Headers whose values are masked, case-insensitive
        public let headers: Set<String>

        /// Whether storage keeps entries unmasked, sinks and export still mask them
        public let storesUnmasked: Bool

        /// Creates masking rules, by default only authorization headers are hidden
        public init(
            keys: Set<String> = [],
            headers: Set<String> = Masking.defaultHeaders,
            storesUnmasked: Bool = false
        ) {
            self.keys = keys
            self.headers = headers
            self.storesUnmasked = storesUnmasked
        }
    }
}
