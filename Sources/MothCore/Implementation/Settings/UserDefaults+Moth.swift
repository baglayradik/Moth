import Foundation

extension UserDefaults {
    /// UserDefaults suite by name, the standard one without a name or for an unavailable suite
    static func moth(suiteName: String?) -> UserDefaults {
        guard let suiteName, let defaults = UserDefaults(suiteName: suiteName) else {
            return UserDefaults.standard
        }

        return defaults
    }
}
