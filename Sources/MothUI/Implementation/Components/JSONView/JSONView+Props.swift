#if os(iOS)
import Foundation
import MothCore

/// Flat list of visible JSON tree nodes
extension JSONView {
    /// Visible tree row
    struct Node: Equatable, Identifiable {
        /// Unique index path from the root, distinct even for keys with dots and brackets
        let id: [Int]

        /// Path like `items[0].id`, empty for a scalar root
        let path: String

        /// Nesting depth, zero at the top level
        let depth: Int

        /// Object key, nil for array elements and a scalar root
        let key: String?

        /// Array element index, nil for other nodes
        let index: Int?

        /// Value text: scalar JSON, an expanded container bracket or `{…} 3` when collapsed
        let preview: String

        /// The row expands or collapses a container
        let isContainer: Bool

        /// A comma follows the value: more elements come after it in the container
        let hasComma: Bool

        /// Whole node value, for copying
        let value: LogValue
    }

    /// Tree rows in JSON syntax: the root is always expanded, collapsed containers have no children
    nonisolated static func nodes(of value: LogValue, expanded: Set<[Int]>) -> [Node] {
        let root = Entry(key: nil, index: nil, path: String(), value: value)

        guard JSONView.isContainer(value) else {
            return [JSONView.scalarNode(root, id: [], depth: Int.zero, hasComma: false)]
        }

        return JSONView.expandedNodes(
            root,
            id: [],
            depth: Int.zero,
            hasComma: false,
            isCollapsible: false,
            expanded: expanded
        )
    }
}

// MARK: - Text

extension JSONView {
    /// Formatted JSON for copying: indented, keys sorted, slashes not escaped
    nonisolated static func text(of value: LogValue) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [
            JSONEncoder.OutputFormatting.prettyPrinted,
            JSONEncoder.OutputFormatting.sortedKeys,
            JSONEncoder.OutputFormatting.withoutEscapingSlashes
        ]

        guard let data = try? encoder.encode(value) else {
            return String()
        }

        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: - Helpers

private extension JSONView {
    /// Container element: key or index, path and value
    struct Entry {
        /// Object key, nil for array elements
        let key: String?

        /// Array element index, nil for object elements
        let index: Int?

        /// Path like `items[0].id`
        let path: String

        /// Element value
        let value: LogValue
    }

    /// Whether the value is an object or an array
    nonisolated static func isContainer(_ value: LogValue) -> Bool {
        switch value {
        case .object, .array:
            return true

        case .null, .bool, .int, .double, .string:
            return false
        }
    }

    /// Container elements in order: object keys alphabetically, array elements by index
    nonisolated static func entries(of value: LogValue, path: String) -> [Entry] {
        switch value {
        case let .object(object):
            return object.keys.sorted().map { key in
                let childPath = path.isEmpty ? key : path + Constants.separator + key

                return Entry(
                    key: key,
                    index: nil,
                    path: childPath,
                    value: object[key] ?? LogValue.null
                )
            }

        case let .array(array):
            return array.enumerated().map { index, element in
                let childPath = path + Constants.indexOpen + String(index) + Constants.indexClose

                return Entry(key: nil, index: index, path: childPath, value: element)
            }

        case .null, .bool, .int, .double, .string:
            return []
        }
    }

    /// Element rows: a scalar, a collapsed container or an expanded one with brackets and children
    nonisolated static func entryNodes(
        _ entry: Entry,
        id: [Int],
        depth: Int,
        hasComma: Bool,
        expanded: Set<[Int]>
    ) -> [Node] {
        guard JSONView.isContainer(entry.value) else {
            return [JSONView.scalarNode(entry, id: id, depth: depth, hasComma: hasComma)]
        }

        guard expanded.contains(id) else {
            let count = JSONView.entries(of: entry.value, path: entry.path).count
            let brackets = JSONView.brackets(of: entry.value)

            return [
                Node(
                    id: id,
                    path: entry.path,
                    depth: depth,
                    key: entry.key,
                    index: entry.index,
                    preview: brackets.open + Constants.ellipsis + brackets.close
                        + Constants.space + String(count),
                    isContainer: true,
                    hasComma: hasComma,
                    value: entry.value
                ),
            ]
        }

        return JSONView.expandedNodes(
            entry,
            id: id,
            depth: depth,
            hasComma: hasComma,
            isCollapsible: true,
            expanded: expanded
        )
    }

    /// Expanded container: an opening bracket row, the children and a closing bracket row
    nonisolated static func expandedNodes(
        _ entry: Entry,
        id: [Int],
        depth: Int,
        hasComma: Bool,
        isCollapsible: Bool,
        expanded: Set<[Int]>
    ) -> [Node] {
        let brackets = JSONView.brackets(of: entry.value)
        let children = JSONView.entries(of: entry.value, path: entry.path)
        var nodes = [
            Node(
                id: id,
                path: entry.path,
                depth: depth,
                key: entry.key,
                index: entry.index,
                preview: brackets.open,
                isContainer: isCollapsible,
                hasComma: false,
                value: entry.value
            ),
        ]

        for (position, child) in children.enumerated() {
            nodes += JSONView.entryNodes(
                child,
                id: id + [position],
                depth: depth + 1,
                hasComma: position < children.count - 1,
                expanded: expanded
            )
        }

        nodes.append(
            Node(
                id: id + [Constants.closingID],
                path: entry.path,
                depth: depth,
                key: nil,
                index: nil,
                preview: brackets.close,
                isContainer: false,
                hasComma: hasComma,
                value: entry.value
            )
        )

        return nodes
    }

    /// Scalar value row with its JSON text
    nonisolated static func scalarNode(
        _ entry: Entry,
        id: [Int],
        depth: Int,
        hasComma: Bool
    ) -> Node {
        let preview: String

        switch entry.value {
        case let .string(string):
            preview = Constants.quote + string + Constants.quote

        case .null:
            preview = Constants.null

        case let .bool(bool):
            preview = bool ? Constants.true : Constants.false

        case let .int(int):
            preview = String(int)

        case let .double(double):
            preview = String(double)

        case .object, .array:
            preview = String()
        }

        return Node(
            id: id,
            path: entry.path,
            depth: depth,
            key: entry.key,
            index: entry.index,
            preview: preview,
            isContainer: false,
            hasComma: hasComma,
            value: entry.value
        )
    }

    /// Opening and closing brackets of a container
    nonisolated static func brackets(of value: LogValue) -> (open: String, close: String) {
        switch value {
        case .array:
            return (Constants.indexOpen, Constants.indexClose)

        case .object, .null, .bool, .int, .double, .string:
            return (Constants.objectOpen, Constants.objectClose)
        }
    }
}

// MARK: - Constants

private extension JSONView {
    enum Constants {
        /// Key separator in a path
        static let separator = "."

        /// Opening bracket of an array and of an index in a path
        static let indexOpen = "["

        /// Closing bracket of an array and of an index in a path
        static let indexClose = "]"

        /// Opening brace of an object
        static let objectOpen = "{"

        /// Closing brace of an object
        static let objectClose = "}"

        /// Ellipsis of a collapsed container
        static let ellipsis = "…"

        /// Space before the element count of a collapsed container
        static let space = " "

        /// Last index in the identifier of a closing bracket row
        static let closingID = -1

        /// String quote
        static let quote = "\""

        /// Text of the null value
        static let null = "null"

        /// Text of the true value
        static let `true` = "true"

        /// Text of the false value
        static let `false` = "false"
    }
}
#endif
