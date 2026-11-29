/// Place in code where a log entry was created
public struct LogSource: Hashable, Codable, Sendable {
    /// File path in #fileID format, such as MyApp/PaymentView.swift
    public let file: String

    /// Name of the function that created the entry
    public let function: String

    /// Line number in the file
    public let line: Int

    /// Creates a source location
    public init(file: String, function: String, line: Int) {
        self.file = file
        self.function = function
        self.line = line
    }
}
