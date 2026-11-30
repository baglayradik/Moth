#if os(iOS)
import Foundation
import MothCore
import SwiftUI
import UIKit

/// Сворачиваемое дерево JSON-значения с копированием значения и пути из меню строки
struct JSONView: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Идентификаторы раскрытых контейнеров
    @State private var expanded = Set<[Int]>()

    /// Показываемое значение
    private let value: LogValue

    /// Создаёт дерево по значению, все контейнеры свёрнуты
    init(value: LogValue) {
        self.value = value
    }

    /// Содержимое дерева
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

// MARK: - Помощники

private extension JSONView {
    /// Строка узла с отступом по глубине и контекстным меню
    func row(for node: Node) -> some View {
        let colors = self.theme.colors
        let chevron = self.expanded.contains(node.id) ? Constants.opened : Constants.closed

        return HStack(alignment: VerticalAlignment.firstTextBaseline, spacing: Constants.gap) {
            Image(systemName: chevron)
                .opacity(node.isContainer ? 1 : Double.zero)
                .foregroundColor(colors.secondaryText)
                .frame(width: Constants.chevronWidth)

            if let label = self.label(for: node) {
                // Ключ занимает свою ширину целиком, переносится только значение
                Text(verbatim: label)
                    .fontWeight(Font.Weight.semibold)
                    .foregroundColor(colors.primaryText)
                    .layoutPriority(Constants.labelPriority)
            }

            // Запятая – часть того же текста, чтобы при переносе она шла сразу за значением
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

    /// Цвет значения: скобки и счётчик контейнера серым, значения основным цветом без раскраски темой
    func valueColor(for node: Node) -> Color {
        let colors = self.theme.colors

        switch node.value {
        case .object, .array:
            return colors.secondaryText

        case .int, .double, .null, .bool, .string:
            return colors.primaryText
        }
    }

    /// Подпись строки: ключ объекта в кавычках, у элементов массива и скобок подписи нет
    func label(for node: Node) -> String? {
        return node.key.map { key in
            return Constants.quote + key + Constants.quote + Constants.colon
        }
    }

    /// Раскрывает или сворачивает контейнер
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

    /// Текст для копирования: строка как есть, остальное JSON с отступами
    func copyText(of value: LogValue) -> String {
        if case let .string(string) = value {
            return string
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [JSONEncoder.OutputFormatting.prettyPrinted, .sortedKeys]

        // Скаляры верхнего уровня кодируются с iOS 13, ошибки здесь невозможны для LogValue
        guard let data = try? encoder.encode(value) else {
            return String()
        }

        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: - Константы

private extension JSONView {
    enum Constants {
        /// Ключ пункта «Скопировать значение»
        static let copyValueKey = "json.copyValue"

        /// Ключ пункта «Скопировать путь»
        static let copyPathKey = "json.copyPath"

        /// Кавычка вокруг ключа
        static let quote = "\""

        /// Запятая после элемента контейнера
        static let comma = ","

        /// Сколько строк занимает значение, полный текст доступен через копирование
        static let lineLimit = 3

        /// Ключ получает ширину раньше значения
        static let labelPriority: Double = 1

        /// Двоеточие после подписи
        static let colon = ":"

        /// Картинка раскрытого контейнера
        static let opened = "chevron.down"

        /// Картинка свёрнутого контейнера
        static let closed = "chevron.right"

        /// Расстояние между строками
        static let spacing: CGFloat = 6

        /// Зазор внутри строки
        static let gap: CGFloat = 4

        /// Ширина места под стрелку
        static let chevronWidth: CGFloat = 12

        /// Отступ на уровень вложенности
        static let indent: CGFloat = 16
    }
}

// MARK: - Превью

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
