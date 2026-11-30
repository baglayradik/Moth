import Foundation

/// Opaque query-order position the next page starts after, valid only for its query, unchecked
package struct LogCursor: Hashable, Sendable {
    /// Entry date in seconds since 1970, as the storage keeps it
    let date: TimeInterval

    /// Entry insertion number, the earlier insert goes first on equal dates
    let seq: Int64
}

// MARK: - Order

extension LogCursor {
    /// Whether this position comes after another in the order, by date and then by insertion
    func isAfter(_ other: LogCursor, in order: LogOrder) -> Bool {
        switch order {
        case .newestFirst:
            return (self.date, self.seq) < (other.date, other.seq)

        case .oldestFirst:
            return (self.date, self.seq) > (other.date, other.seq)
        }
    }
}

/// Page of entries in query order
package struct LogPage: Sendable {
    /// Entries of the page
    package let entries: [LogEntry]

    /// Cursor of the next page, nil when entries ran out
    package let next: LogCursor?
}

/// In-memory entry with its insertion number
struct StoredEntry: Sendable {
    /// Insertion number that grows with each entry and stays when others are removed
    let seq: Int64

    /// The entry itself
    let entry: LogEntry

    /// Entry position in export order
    var cursor: LogCursor {
        return LogCursor(date: self.entry.date.timeIntervalSince1970, seq: self.seq)
    }
}

// MARK: - Array of Stored Entries

extension Array where Element == StoredEntry {
    /// Appends entries numbered from firstSeq and drops the oldest ones over the limit
    mutating func append(_ entries: [LogEntry], firstSeq: Int64, limit: Int) {
        self.append(contentsOf: entries.enumerated().map { index, entry in
            return StoredEntry(seq: firstSeq + Int64(index), entry: entry)
        })

        let overflow = self.count - limit

        guard overflow > .zero else {
            return
        }

        self.removeFirst(overflow)
    }

    /// Page of filtered entries after the cursor in query order, ignoring its limit and offset
    func page(matching query: LogQuery, after cursor: LogCursor?, limit: Int) -> LogPage {
        let order = query.order
        let rows = self
            .filter { stored in
                let isAfter = cursor.map { cursor in
                    return stored.cursor.isAfter(cursor, in: order)
                } ?? true

                return isAfter && query.matches(stored.entry)
            }
            .sorted { lhs, rhs in
                return rhs.cursor.isAfter(lhs.cursor, in: order)
            }
            .prefix(Swift.max(limit, 1))

        let next = rows.count < limit ? nil : rows.last?.cursor

        return LogPage(entries: rows.map { stored in return stored.entry }, next: next)
    }
}
