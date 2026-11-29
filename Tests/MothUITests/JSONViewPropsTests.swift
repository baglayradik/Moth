#if os(iOS)
import MothCore
import Testing
@testable import MothUI

/// Тесты плоского списка узлов JSON-дерева
struct JSONViewPropsTests {
    /// Объект с массивом объектов
    private let value = JSONValue.object([
        "items": JSONValue.array([JSONValue.object(["id": JSONValue.int(1)])]),
    ])

    /// Раскрытое дерево показывает скобки корня и контейнеров, пути через точки и индексы
    @Test("Раскрытое дерево → скобки, пути через точки и индексы, отступы по глубине")
    func expandedTreeShowsBracketsAndPaths() {
        let expanded: Set<[Int]> = [[0], [0, 0]]
        let nodes = JSONView.nodes(of: self.value, expanded: expanded)

        #expect(nodes.map(\.preview) == ["{", "[", "{", "1", "}", "]", "}"])
        #expect(
            nodes.map(\.path) == ["", "items", "items[0]", "items[0].id", "items[0]", "items", ""]
        )
        #expect(nodes.map(\.depth) == [0, 1, 2, 3, 2, 1, 0])
        #expect(nodes.map(\.id) == [[], [0], [0, 0], [0, 0, 0], [0, 0, -1], [0, -1], [-1]])
        #expect(nodes.map(\.isContainer) == [false, true, true, false, false, false, false])
    }

    /// Свёрнутый контейнер показан одной строкой со скобками и числом элементов
    @Test("Свёрнутый массив → «[…] 1» между скобками корня")
    func collapsedContainerIsOneLine() {
        let nodes = JSONView.nodes(of: self.value, expanded: [])

        #expect(nodes.map(\.preview) == ["{", "[…] 1", "}"])
        #expect(nodes.map(\.isContainer) == [false, true, false])
    }

    /// Скаляры как в JSON, запятые после всех элементов, кроме последнего
    @Test("Массив скаляров → JSON-текст значений, запятые кроме последнего")
    func scalarsAreJSONTextWithCommas() {
        let nodes = JSONView.nodes(
            of: JSONValue.array([
                JSONValue.string("a"),
                JSONValue.null,
                JSONValue.bool(true),
                JSONValue.double(1.5),
            ]),
            expanded: []
        )

        #expect(nodes.map(\.preview) == ["[", "\"a\"", "null", "true", "1.5", "]"])
        #expect(nodes.map(\.hasComma) == [false, true, true, true, false, false])
        #expect(nodes.map(\.path) == ["", "[0]", "[1]", "[2]", "[3]", ""])
    }

    /// Ключ с точкой и вложенный путь с тем же текстом не делят идентификатор
    @Test("Ключ «a.b» и вложенный a → b → идентификаторы строк различны")
    func dottedKeyDoesNotCollideWithNestedPath() {
        let value = JSONValue.object([
            "a.b": JSONValue.int(1),
            "a": JSONValue.object(["b": JSONValue.int(2)]),
        ])
        let nodes = JSONView.nodes(of: value, expanded: [[0]])

        #expect(nodes.map(\.path) == ["", "a", "a.b", "a", "a.b", ""])
        #expect(Set(nodes.map(\.id)).count == 6)
    }

    /// Скалярный корень – один узел с пустым путём
    @Test("Скалярный корень → один узел с пустым путём")
    func scalarRootIsSingleNode() {
        let nodes = JSONView.nodes(of: JSONValue.int(7), expanded: [])

        #expect(nodes.map(\.path) == [""])
        #expect(nodes.first?.key == nil)
    }

    /// Скопированный JSON отформатирован, ключи по алфавиту, слэши не экранированы
    @Test("Объект → JSON с отступами, ключами по алфавиту и слэшами без экранирования")
    func copiedTextIsPrettyJSON() {
        let value = JSONValue.object([
            "b": JSONValue.int(1),
            "a": JSONValue.string("x/y"),
        ])

        #expect(JSONView.text(of: value) == "{\n  \"a\" : \"x/y\",\n  \"b\" : 1\n}")
    }
}
#endif
