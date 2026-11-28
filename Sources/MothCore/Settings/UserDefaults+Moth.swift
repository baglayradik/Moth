import Foundation

extension UserDefaults {
    /// Набор UserDefaults по имени, без имени или для недоступного набора – стандартный
    static func moth(suiteName: String?) -> UserDefaults {
        guard let suiteName, let defaults = UserDefaults(suiteName: suiteName) else {
            return UserDefaults.standard
        }

        return defaults
    }
}
