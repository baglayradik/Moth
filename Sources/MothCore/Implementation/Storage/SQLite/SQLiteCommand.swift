/// SQL command or fragment text with its parameters
struct SQLiteCommand {
    /// Command text with ? parameters
    let sql: String

    /// Parameter values in the order they appear in the text
    let values: [SQLiteValue]
}
