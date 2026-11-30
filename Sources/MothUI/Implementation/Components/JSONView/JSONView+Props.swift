#if os(iOS)
import Foundation
import MothCore

/// Плоский список видимых узлов JSON-дерева
extension JSONView {
    /// Видимая строка дерева
    struct Node: Equatable, Identifiable {
        /// Уникальный индексный путь от корня, не пересекается даже при ключах с точкой и скобкой
        let id: [Int]

        /// Путь вида `items[0].id`, у скалярного корня пустой
        let path: String

        /// Глубина вложенности, у верхнего уровня ноль
        let depth: Int

        /// Ключ объекта, у элементов массива и скалярного корня nil
        let key: String?

        /// Номер элемента массива, у остальных узлов nil
        let index: Int?

        /// Текст значения: JSON скаляра, скобка раскрытого контейнера или `{…} 3` у свёрнутого
        let preview: String

        /// Строка раскрывает или сворачивает контейнер
        let isContainer: Bool

        /// После значения стоит запятая: за ним в контейнере есть ещё элементы
        let hasComma: Bool

        /// Значение узла целиком, для копирования
        let value: LogValue
    }

    /// Строки дерева в синтаксисе JSON: корень всегда раскрыт, у свёрнутых контейнеров нет детей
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

// MARK: - Текст

extension JSONView {
    /// Отформатированный JSON для копирования: отступы, ключи по алфавиту, слэши без экранирования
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

// MARK: - Помощники

private extension JSONView {
    /// Элемент контейнера: ключ или номер, путь и значение
    struct Entry {
        /// Ключ объекта, у элементов массива nil
        let key: String?

        /// Номер элемента массива, у элементов объекта nil
        let index: Int?

        /// Путь вида `items[0].id`
        let path: String

        /// Значение элемента
        let value: LogValue
    }

    /// Является ли значение объектом или массивом
    nonisolated static func isContainer(_ value: LogValue) -> Bool {
        switch value {
        case .object, .array:
            return true

        case .null, .bool, .int, .double, .string:
            return false
        }
    }

    /// Элементы контейнера по порядку: ключи объекта по алфавиту, элементы массива по номеру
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

    /// Строки элемента: скаляр, свёрнутый контейнер или раскрытый со скобками и детьми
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

    /// Раскрытый контейнер: строка с открывающей скобкой, дети и строка с закрывающей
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

    /// Строка скалярного значения с его JSON-текстом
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

    /// Открывающая и закрывающая скобки контейнера
    nonisolated static func brackets(of value: LogValue) -> (open: String, close: String) {
        switch value {
        case .array:
            return (Constants.indexOpen, Constants.indexClose)

        case .object, .null, .bool, .int, .double, .string:
            return (Constants.objectOpen, Constants.objectClose)
        }
    }
}

// MARK: - Константы

private extension JSONView {
    enum Constants {
        /// Разделитель ключей в пути
        static let separator = "."

        /// Открывающая скобка массива и индекса в пути
        static let indexOpen = "["

        /// Закрывающая скобка массива и индекса в пути
        static let indexClose = "]"

        /// Открывающая скобка объекта
        static let objectOpen = "{"

        /// Закрывающая скобка объекта
        static let objectClose = "}"

        /// Многоточие свёрнутого контейнера
        static let ellipsis = "…"

        /// Пробел перед числом элементов свёрнутого контейнера
        static let space = " "

        /// Последний номер в идентификаторе строки с закрывающей скобкой
        static let closingID = -1

        /// Кавычка строки
        static let quote = "\""

        /// Текст значения null
        static let null = "null"

        /// Текст значения true
        static let `true` = "true"

        /// Текст значения false
        static let `false` = "false"
    }
}
#endif
