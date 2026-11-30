#if os(iOS)
import Foundation
import MothCore
import SwiftUI
import UIKit

/// Collapsible JSON value tree with copying of the value and path from the row menu
struct JSONView: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Identifiers of expanded containers
    @State private var expanded = Set<[Int]>()

    /// Displayed value
    private let value: LogValue

    /// Creates a tree from the value with all containers collapsed
    init(value: LogValue) {
        self.value = value
    }

    /// Tree content
    var body: some View {
        let nodes = JSONView.nodes(of: self.value, expanded: self.expanded)

        return LazyVStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
            ForEach(nodes) { node in
                self.row(for: node)
            }
        }
        .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
    }
}

// MARK: - Helpers

private extension JSONView {
    /// Node row indented by depth with a context menu
    func row(for node: Node) -> some View {
        let colors = self.theme.colors
        let chevron = self.expanded.contains(node.id) ? Constants.opened : Constants.closed

        return HStack(alignment: VerticalAlignment.firstTextBaseline, spacing: Constants.gap) {
            Image(systemName: chevron)
                .opacity(node.isContainer ? 1 : Double.zero)
                .foregroundColor(colors.secondaryText)
                .frame(width: Constants.chevronWidth)

            if let label = self.label(for: node) {
                // The key takes its full width, only the value wraps
                Text(verbatim: label)
                    .fontWeight(Font.Weight.semibold)
                    .foregroundColor(colors.primaryText)
                    .layoutPriority(Constants.labelPriority)
            }

            // The comma is part of the same text so it stays right after the value when wrapping
            MaskedText(
                node.preview,
                breaksAnywhere: true,
                suffix: node.hasComma ? Constants.comma : nil
            )
            .lineLimit(Constants.lineLimit)
            .foregroundColor(self.valueColor(for: node))
        }
        .font(self.theme.fonts.monospacedCaption)
        .padding(.leading, CGFloat(node.depth) * Constants.indent)
        .contentShape(Rectangle())
        .onTapGesture {
            self.toggle(node)
        }
        .contextMenu {
            Button(Strings.text(Constants.copyValueKey)) {
                UIPasteboard.general.string = self.copyText(of: node.value)
            }

            Button(Strings.text(Constants.copyPathKey)) {
                UIPasteboard.general.string = node.path
            }
        }
    }

    /// Value color: container brackets and counter in gray, values in the primary color unthemed
    func valueColor(for node: Node) -> Color {
        let colors = self.theme.colors

        switch node.value {
        case .object, .array:
            return colors.secondaryText

        case .int, .double, .null, .bool, .string:
            return colors.primaryText
        }
    }

    /// Row label: a quoted object key, array elements and brackets have none
    func label(for node: Node) -> String? {
        return node.key.map { key in
            return Constants.quote + key + Constants.quote + Constants.colon
        }
    }

    /// Expands or collapses a container
    func toggle(_ node: Node) {
        guard node.isContainer else {
            return
        }

        if self.expanded.contains(node.id) {
            self.expanded.remove(node.id)
        } else {
            self.expanded.insert(node.id)
        }
    }

    /// Text to copy: a string as is, anything else as indented JSON
    func copyText(of value: LogValue) -> String {
        if case let .string(string) = value {
            return string
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [JSONEncoder.OutputFormatting.prettyPrinted, .sortedKeys]

        // Top-level scalars encode since iOS 13, so errors cannot happen here for LogValue
        guard let data = try? encoder.encode(value) else {
            return String()
        }

        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: - Constants

private extension JSONView {
    enum Constants {
        /// Key of the Copy Value menu item
        static let copyValueKey = "json.copyValue"

        /// Key of the Copy Path menu item
        static let copyPathKey = "json.copyPath"

        /// Quote around a key
        static let quote = "\""

        /// Comma after a container element
        static let comma = ","

        /// How many lines a value takes, the full text is available by copying
        static let lineLimit = 3

        /// The key gets its width before the value
        static let labelPriority: Double = 1

        /// Colon after the label
        static let colon = ":"

        /// Image of an expanded container
        static let opened = "chevron.down"

        /// Image of a collapsed container
        static let closed = "chevron.right"

        /// Spacing between rows
        static let spacing: CGFloat = 6

        /// Gap within a row
        static let gap: CGFloat = 4

        /// Width of the space for the arrow
        static let chevronWidth: CGFloat = 12

        /// Indent per nesting level
        static let indent: CGFloat = 16
    }
}

// MARK: - Previews

#if DEBUG
struct JSONView_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            JSONView(
                value: LogValue.object([
                    "name": LogValue.string("Moth"),
                    "items": LogValue.array([
                        LogValue.object(["id": LogValue.int(1)]),
                    ]),
                ])
            )
            .padding()
            .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
