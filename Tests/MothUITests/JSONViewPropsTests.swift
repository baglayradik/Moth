#if os(iOS)
import MothCore
import Testing
@testable import MothUI

/// JSON tree flat node list tests
struct JSONViewPropsTests {
    /// Object with an array of objects
    private let value = LogValue.object([
        "items": LogValue.array([LogValue.object(["id": LogValue.int(1)])]),
    ])

    /// Expanded tree shows root and container brackets, paths with dots and indices
    @Test("Expanded tree → brackets, dotted paths and indices, indents by depth")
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

    /// Collapsed container is one line with brackets and element count
    @Test("Collapsed array → «[…] 1» between the root brackets")
    func collapsedContainerIsOneLine() {
        let nodes = JSONView.nodes(of: self.value, expanded: [])

        #expect(nodes.map(\.preview) == ["{", "[…] 1", "}"])
        #expect(nodes.map(\.isContainer) == [false, true, false])
    }

    /// Scalars as in JSON, commas after all elements except the last
    @Test("Array of scalars → JSON text of values, commas except the last")
    func scalarsAreJSONTextWithCommas() {
        let nodes = JSONView.nodes(
            of: LogValue.array([
                LogValue.string("a"),
                LogValue.null,
                LogValue.bool(true),
                LogValue.double(1.5),
            ]),
            expanded: []
        )

        #expect(nodes.map(\.preview) == ["[", "\"a\"", "null", "true", "1.5", "]"])
        #expect(nodes.map(\.hasComma) == [false, true, true, true, false, false])
        #expect(nodes.map(\.path) == ["", "[0]", "[1]", "[2]", "[3]", ""])
    }

    /// Key with a dot and a nested path with the same text do not share an identifier
    @Test("Key «a.b» and nested a → b → row identifiers differ")
    func dottedKeyDoesNotCollideWithNestedPath() {
        let value = LogValue.object([
            "a.b": LogValue.int(1),
            "a": LogValue.object(["b": LogValue.int(2)]),
        ])
        let nodes = JSONView.nodes(of: value, expanded: [[0]])

        #expect(nodes.map(\.path) == ["", "a", "a.b", "a", "a.b", ""])
        #expect(Set(nodes.map(\.id)).count == 6)
    }

    /// Scalar root is one node with an empty path
    @Test("Scalar root → one node with an empty path")
    func scalarRootIsSingleNode() {
        let nodes = JSONView.nodes(of: LogValue.int(7), expanded: [])

        #expect(nodes.map(\.path) == [""])
        #expect(nodes.first?.key == nil)
    }

    /// Copied JSON is formatted, keys sorted, slashes not escaped
    @Test("Object → indented JSON, keys sorted, slashes unescaped")
    func copiedTextIsPrettyJSON() {
        let value = LogValue.object([
            "b": LogValue.int(1),
            "a": LogValue.string("x/y"),
        ])

        #expect(JSONView.text(of: value) == "{\n  \"a\" : \"x/y\",\n  \"b\" : 1\n}")
    }
}
#endif
