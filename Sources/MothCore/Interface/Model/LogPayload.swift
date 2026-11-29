/// Модель приложения, которую можно прикрепить к записи лога
public protocol LogPayload: Codable, Hashable, Sendable {
    /// Идентификатор вида нагрузки, по нему запись находит свою модель
    static var kind: String { get }
}
