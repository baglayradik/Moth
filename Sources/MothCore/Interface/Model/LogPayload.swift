/// App model that can be attached to a log entry
public protocol LogPayload: Codable, Hashable, Sendable {
    /// Name of the payload kind, used to decode an entry payload back into this model
    static var kind: String { get }
}
