import Foundation

// MARK: - Поиск по тексту

extension SQLiteLogStorage {
    /// Условие поиска подстроки, ESCAPE только при спецсимволах LIKE, иначе trigram не работает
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

// MARK: - Шаблон LIKE

private extension SQLiteLogStorage {
    /// Шаблон LIKE для поиска подстроки, где спецсимволы LIKE экранированы
    static func escapedLikePattern(_ text: String) -> String {
        let escaped = Constants.likeSpecialCharacters.reduce(text) { result, character in
            let escapedCharacter = Constants.likeEscape + character

            return result.replacingOccurrences(of: character, with: escapedCharacter)
        }

        return Constants.likeWildcard + escaped + Constants.likeWildcard
    }
}

// MARK: - Константы

private extension SQLiteLogStorage {
    enum Constants {
        /// Поиск подстроки в тексте записи через индекс trigram
        static let textCondition =
            "rowid IN (SELECT rowid FROM entries_fts WHERE search_text LIKE ?)"

        /// Поиск подстроки со спецсимволами LIKE, с ESCAPE таблица trigram читается целиком
        static let escapedTextCondition =
            "rowid IN (SELECT rowid FROM entries_fts WHERE search_text LIKE ? ESCAPE '\\')"

        /// Символ экранирования в шаблоне LIKE
        static let likeEscape = "\\"

        /// Спецсимволы LIKE, символ экранирования идёт первым, чтобы не экранировать дважды
        static let likeSpecialCharacters = [likeEscape, "%", "_"]

        /// Любая последовательность символов в шаблоне LIKE
        static let likeWildcard = "%"
    }
}
