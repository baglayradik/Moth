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

        /// Краткое значение: счётчик контейнера или JSON-текст скаляра
        let preview: String

        /// Узел – объект или массив
        let isContainer: Bool

        /// Значение узла целиком, для копирования
        let value: JSONValue
    }

    /// Узлы дерева без детей свёрнутых контейнеров, у контейнерного корня сам корень не показан
    nonisolated static func nodes(of value: JSONValue, expanded: Set<[Int]>) -> [Node] {
        switch value {
        case .object, .array:
            return JSONView.children(
                of: value,
                parent: [],
                path: String(),
                depth: Int.zero,
                expanded: expanded
            )

        case .null, .bool, .int, .double, .string:
            return [
                JSONView.node(
                    id: [],
                    path: String(),
                    depth: Int.zero,
                    key: nil,
                    index: nil,
                    value: value
                ),
            ]
        }
    }
}

// MARK: - Текст

extension JSONView {
    /// Отформатированный JSON для копирования: отступы, ключи по алфавиту, слэши без экранирования
    nonisolated static func text(of value: JSONValue) -> String {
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
    /// Узлы потомков контейнера вместе с их раскрытыми потомками
    nonisolated static func children(
        of value: JSONValue,
        parent: [Int],
        path: String,
        depth: Int,
        expanded: Set<[Int]>
    ) -> [Node] {
        var entries = [(key: String?, index: Int?, path: String, value: JSONValue)]()

        switch value {
        case let .object(object):
            for key in object.keys.sorted() {
                let childPath = path.isEmpty ? key : path + Constants.separator + key
                entries.append((key, nil, childPath, object[key] ?? JSONValue.null))
            }

        case let .array(array):
            for (index, element) in array.enumerated() {
                let childPath = path + Constants.indexOpen + String(index) + Constants.indexClose
                entries.append((nil, index, childPath, element))
            }

        case .null, .bool, .int, .double, .string:
            return []
        }

        var result = [Node]()

        for (position, entry) in entries.enumerated() {
            let node = JSONView.node(
                id: parent + [position],
                path: entry.path,
                depth: depth,
                key: entry.key,
                index: entry.index,
                value: entry.value
            )
            result.append(node)

            if node.isContainer, expanded.contains(node.id) {
                result += JSONView.children(
                    of: entry.value,
                    parent: node.id,
                    path: entry.path,
                    depth: depth + 1,
                    expanded: expanded
                )
            }
        }

        return result
    }

    /// Узел для значения
    nonisolated static func node(
        id: [Int],
        path: String,
        depth: Int,
        key: String?,
        index: Int?,
        value: JSONValue
    ) -> Node {
        let preview: String
        var isContainer = false

        switch value {
        case let .object(object):
            preview = Constants.objectOpen + String(object.count) + Constants.objectClose
            isContainer = true

        case let .array(array):
            preview = Constants.indexOpen + String(array.count) + Constants.indexClose
            isContainer = true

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
        }

        return Node(
            id: id,
            path: path,
            depth: depth,
            key: key,
            index: index,
            preview: preview,
            isContainer: isContainer,
            value: value
        )
    }
}

// MARK: - Константы

private extension JSONView {
    enum Constants {
        /// Разделитель ключей в пути
        static let separator = "."

        /// Начало индекса и счётчика массива
        static let indexOpen = "["

        /// Конец индекса и счётчика массива
        static let indexClose = "]"

        /// Начало счётчика объекта
        static let objectOpen = "{"

        /// Конец счётчика объекта
        static let objectClose = "}"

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
