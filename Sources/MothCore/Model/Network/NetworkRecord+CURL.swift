extension NetworkRecord {
    /// Запрос в виде cURL-команды
    public var cURL: String {
        let request = self.request
        let headers = request.headers.sorted { lhs, rhs in return lhs.key < rhs.key }

        let methodParts = [
            Constants.command,
            Constants.methodFlag,
            NetworkRecord.quotedMethod(request.method),
        ]
        let headerParts = headers.flatMap { name, value in
            let header = name + Constants.headerSeparator + value

            return [Constants.headerFlag, NetworkRecord.quoted(header)]
        }

        let bodyParts = request.body.map { body in
            return [Constants.bodyFlag, NetworkRecord.quoted(body)]
        }

        let urlParts = [NetworkRecord.quoted(request.url)]
        let parts = methodParts + urlParts + headerParts + (bodyParts ?? [])

        return parts.joined(separator: Constants.partSeparator)
    }
}

// MARK: - Кавычки

private extension NetworkRecord {
    /// Обычный метод из заглавных латинских букв как есть, любой другой – в кавычках
    static func quotedMethod(_ method: String) -> String {
        let isPlain = method.isEmpty == false && method.unicodeScalars.allSatisfy { scalar in
            return Constants.plainMethodLetters.contains(scalar)
        }

        return isPlain ? method : NetworkRecord.quoted(method)
    }

    /// Оборачивает значение в одинарные кавычки и экранирует кавычки внутри
    static func quoted(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: Constants.quote, with: Constants.escapedQuote)

        return Constants.quote + escaped + Constants.quote
    }
}

// MARK: - Константы

private extension NetworkRecord {
    enum Constants {
        /// Имя команды
        static let command = "curl"

        /// Флаг метода запроса
        static let methodFlag = "-X"

        /// Буквы обычного метода, его можно передать оболочке без кавычек
        static let plainMethodLetters: ClosedRange<Unicode.Scalar> = "A"..."Z"

        /// Флаг заголовка
        static let headerFlag = "-H"

        /// Флаг тела запроса
        static let bodyFlag = "-d"

        /// Разделитель имени и значения заголовка
        static let headerSeparator = ": "

        /// Разделитель частей команды
        static let partSeparator = " "

        /// Одинарная кавычка оболочки
        static let quote = "'"

        /// Кавычка внутри строки в одинарных кавычках: закрыть, экранировать, открыть
        static let escapedQuote = "'\\''"
    }
}
