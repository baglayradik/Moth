/// Место в коде, где создана запись лога
public struct LogSource: Hashable, Codable, Sendable {
    /// Путь к файлу в формате #fileID, например MyApp/PaymentView.swift
    public let file: String

    /// Имя функции, из которой сделана запись
    public let function: String

    /// Номер строки в файле
    public let line: Int

    /// Создаёт место в коде из файла, функции и строки
    public init(file: String, function: String, line: Int) {
        self.file = file
        self.function = function
        self.line = line
    }
}
