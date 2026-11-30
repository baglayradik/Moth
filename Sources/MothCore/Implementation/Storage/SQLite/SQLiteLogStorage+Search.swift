import Foundation

// MARK: - Text Search

extension SQLiteLogStorage {
    /// Substring search condition, ESCAPE only with LIKE special characters or trigram is skipped
    static func textCondition(_ text: String) -> SQLiteCommand {
        let hasSpecialCharacters = Constants.likeSpecialCharacters.contains { character in
            return text.contains(character)
        }

        guard hasSpecialCharacters else {
            let pattern = Constants.likeWildcard + text + Constants.likeWildcard

            return SQLiteCommand(sql: Constants.textCondition, values: [.text(pattern)])
        }

        return SQLiteCommand(
            sql: Constants.escapedTextCondition,
            values: [.text(SQLiteLogStorage.escapedLikePattern(text))]
        )
    }
}

// MARK: - LIKE Pattern

private extension SQLiteLogStorage {
    /// LIKE pattern for substring search with LIKE special characters escaped
    static func escapedLikePattern(_ text: String) -> String {
        let escaped = Constants.likeSpecialCharacters.reduce(text) { result, character in
            let escapedCharacter = Constants.likeEscape + character

            return result.replacingOccurrences(of: character, with: escapedCharacter)
        }

        return Constants.likeWildcard + escaped + Constants.likeWildcard
    }
}

// MARK: - Constants

private extension SQLiteLogStorage {
    enum Constants {
        /// Substring search in the entry text through the trigram index
        static let textCondition =
            "rowid IN (SELECT rowid FROM entries_fts WHERE search_text LIKE ?)"

        /// Substring search with LIKE special characters, ESCAPE makes trigram scan the whole table
        static let escapedTextCondition =
            "rowid IN (SELECT rowid FROM entries_fts WHERE search_text LIKE ? ESCAPE '\\')"

        /// Escape character in a LIKE pattern
        static let likeEscape = "\\"

        /// LIKE special characters, the escape character first so nothing is escaped twice
        static let likeSpecialCharacters = [likeEscape, "%", "_"]

        /// Any character sequence in a LIKE pattern
        static let likeWildcard = "%"
    }
}
