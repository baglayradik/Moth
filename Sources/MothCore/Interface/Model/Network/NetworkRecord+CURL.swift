extension NetworkRecord {
    /// Request as a cURL command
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

// MARK: - Quoting

private extension NetworkRecord {
    /// Method as is when it is plain uppercase Latin letters, quoted otherwise
    static func quotedMethod(_ method: String) -> String {
        let isPlain = method.isEmpty == false && method.unicodeScalars.allSatisfy { scalar in
            return Constants.plainMethodLetters.contains(scalar)
        }

        return isPlain ? method : NetworkRecord.quoted(method)
    }

    /// Wraps the value in single quotes and escapes the quotes inside
    static func quoted(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: Constants.quote, with: Constants.escapedQuote)

        return Constants.quote + escaped + Constants.quote
    }
}

// MARK: - Constants

private extension NetworkRecord {
    enum Constants {
        /// Command name
        static let command = "curl"

        /// Request method flag
        static let methodFlag = "-X"

        /// Letters of a plain method that the shell accepts without quotes
        static let plainMethodLetters: ClosedRange<Unicode.Scalar> = "A"..."Z"

        /// Header flag
        static let headerFlag = "-H"

        /// Request body flag
        static let bodyFlag = "-d"

        /// Separator between a header name and value
        static let headerSeparator = ": "

        /// Separator between command parts
        static let partSeparator = " "

        /// Shell single quote
        static let quote = "'"

        /// Quote inside a single-quoted string: close, escape, reopen
        static let escapedQuote = "'\\''"
    }
}
