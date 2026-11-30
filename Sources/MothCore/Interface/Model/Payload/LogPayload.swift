/// App model that can be attached to a log entry
public protocol LogPayload: Codable, Hashable, Sendable {
    /// Name of the payload kind, used to decode an entry payload back into this model
    static var kind: String { get }
}

// MARK: - String

extension String: LogPayload {
    /// Kind of a payload that is plain text, a string with a JSON object or array is stored as JSON
    public static let kind = "text"
}
