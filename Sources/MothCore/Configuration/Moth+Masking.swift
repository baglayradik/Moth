extension Moth {
    /// Правила скрытия персональных данных в записях перед сохранением
    public struct Masking: Hashable, Sendable {
        /// Заголовки авторизации, которые маскируются по умолчанию
        public static let defaultHeaders: Set<String> = ["authorization", "cookie", "set-cookie"]

        /// Ключи метаданных, query, форм и JSON, значения которых маскируются, без учёта регистра
        public let keys: Set<String>

        /// Заголовки, значения которых маскируются, без учёта регистра
        public let headers: Set<String>

        /// Хранить ли записи без маскирования
        public let storesUnmasked: Bool

        /// Создаёт правила маскирования, по умолчанию скрыты заголовки авторизации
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
