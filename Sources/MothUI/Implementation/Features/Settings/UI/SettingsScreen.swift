#if os(iOS)
import MothCore
import SwiftUI

/// Storage, time zone and category settings
struct SettingsScreen: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Settings model
    @StateObject private var model: SettingsModel

    /// Category whose clearing confirmation is requested
    @State private var clearingCategory: LogCategory?

    /// Text of the last loading or clearing error
    @State private var errorText: String?

    /// Time zone of entry timestamps, read by every viewer screen
    @Binding private var timeZone: TimeZone

    /// Creates the screen from a logger and a time zone binding
    init(store: any LogStore, timeZone: Binding<TimeZone>) {
        self._model = StateObject(wrappedValue: SettingsModel(store: store))
        self._timeZone = timeZone
    }

    /// Screen content
    var body: some View {
        return ScrollView {
            VStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
                if let errorText = self.errorText {
                    Text(verbatim: errorText)
                        .font(self.theme.fonts.caption)
                        .foregroundColor(self.theme.colors.levels.error)
                }

                self.storageCard
                self.displayCard

                ForEach(self.model.categories, id: \.self) { category in
                    self.card(for: category)
                }
            }
            .padding(.horizontal, Constants.horizontalInset)
            .padding(.top, Constants.topInset)
            .padding(.bottom, Constants.bottomInset)
        }
        .background(self.theme.colors.background.ignoresSafeArea())
        .navigationTitle(Text(verbatim: Strings.text(Constants.titleKey)))
        .navigationBarTitleDisplayMode(NavigationBarItem.TitleDisplayMode.inline)
        .task {
            await self.reload()
        }
        .alert(
            Strings.text(Constants.clearTitleKey),
            isPresented: self.isConfirmationPresented,
            presenting: self.clearingCategory
        ) { _ in
            Button(Strings.text(Constants.cancelKey), role: ButtonRole.cancel) {}

            Button(Strings.text(Constants.clearActionKey), role: ButtonRole.destructive) {
                self.clearSelectedCategory()
            }
        } message: { category in
            Text(
                verbatim: String(format: Strings.text(Constants.clearConfirmKey), category.rawValue)
            )
        }
    }
}

// MARK: - Storage and display

private extension SettingsScreen {
    /// Row of the "Storage" card
    enum StorageRow: CaseIterable {
        /// Entry age
        case age

        /// Log size
        case size
    }

    /// "Storage" card: entry age, log size and used space
    var storageCard: some View {
        return SectionCard(title: Strings.text(Constants.storageKey)) {
            VStack(alignment: HorizontalAlignment.leading, spacing: CGFloat.zero) {
                SectionRows(items: StorageRow.allCases) { row in
                    self.storageRow(row)
                        .font(self.theme.fonts.body)
                        .padding(.vertical, Constants.rowVerticalPadding)
                }

                if let used = self.model.usedSize {
                    Text(
                        verbatim: SettingsModel.usedText(
                            used,
                            limit: self.model.retention.maxSize?.bytes
                        )
                    )
                    .font(self.theme.fonts.caption)
                    .foregroundColor(self.theme.colors.secondaryText)
                    .padding(.top, Constants.usedTopPadding)
                }
            }
        }
    }

    /// "Storage" card row by its kind
    @ViewBuilder func storageRow(_ row: StorageRow) -> some View {
        switch row {
        case .age:
            self.picker(
                Constants.ageKey,
                selection: self.retentionBinding(\.maxAge?.seconds) { maxAge in
                    try await self.model.setMaxAge(maxAge)
                },
                options: SettingsModel.ageOptions(including: self.model.retention.maxAge?.seconds),
                text: { maxAge in return SettingsModel.ageText(maxAge) }
            )

        case .size:
            self.picker(
                Constants.sizeKey,
                selection: self.retentionBinding(\.maxSize?.bytes) { maxSize in
                    try await self.model.setMaxSize(maxSize)
                },
                options: SettingsModel.sizeOptions(including: self.model.retention.maxSize?.bytes),
                text: { maxSize in return SettingsModel.sizeText(maxSize) }
            )
        }
    }

    /// "Display" card with the time zone
    var displayCard: some View {
        return SectionCard(title: Strings.text(Constants.displayKey)) {
            self.picker(
                Constants.timeZoneKey,
                selection: self.timeZoneBinding,
                options: self.model.timeZoneOptions(selected: self.timeZone),
                text: { identifier in return SettingsModel.timeZoneTitle(identifier) }
            )
            .font(self.theme.fonts.body)
            .padding(.vertical, Constants.rowVerticalPadding)
        }
    }

    /// Row with a label on the left and a value picker menu on the right
    func picker<Value: Hashable>(
        _ key: String,
        selection: Binding<Value>,
        options: [Value],
        text: @escaping (Value) -> String
    ) -> some View {
        return HStack(spacing: Constants.pickerSpacing) {
            Text(verbatim: Strings.text(key))
                .foregroundColor(self.theme.colors.primaryText)

            Spacer(minLength: Constants.pickerSpacing)

            Menu {
                Picker(selection: selection) {
                    ForEach(options, id: \.self) { option in
                        Text(verbatim: text(option)).tag(option)
                    }
                } label: {
                    EmptyView()
                }
            } label: {
                HStack(spacing: Constants.chevronSpacing) {
                    Text(verbatim: text(selection.wrappedValue))

                    Image(systemName: Constants.chevronImage)
                        .imageScale(Image.Scale.small)
                }
                .foregroundColor(self.theme.colors.secondaryText)
            }
        }
    }

    /// Storage limit binding: reads the model, a write saves the limit and shows the error
    func retentionBinding<Value: Sendable>(
        _ keyPath: KeyPath<LogRetention, Value>,
        save: @escaping (Value) async throws -> Void
    ) -> Binding<Value> {
        return Binding(
            get: { return self.model.retention[keyPath: keyPath] },
            set: { value in
                Task {
                    do {
                        try await save(value)
                        self.errorText = nil
                    } catch {
                        self.errorText = error.localizedDescription
                    }
                }
            }
        )
    }

    /// Menu binding to the time zone identifier, an unknown identifier is not saved
    var timeZoneBinding: Binding<String> {
        return Binding(
            get: { return self.timeZone.identifier },
            set: { identifier in
                guard let timeZone = TimeZone(identifier: identifier) else {
                    return
                }

                self.timeZone = timeZone
            }
        )
    }
}

// MARK: - Rows

private extension SettingsScreen {
    /// Category card row
    enum Row: CaseIterable {
        /// Log write toggle
        case storage

        /// Console output toggle
        case console

        /// Red clear button
        case clear
    }

    /// Category card "network · 842 entries" with toggles and clearing
    func card(for category: LogCategory) -> some View {
        let title = SettingsModel.title(for: category, count: self.model.counts[category])

        return SectionCard(title: title) {
            SectionRows(items: Row.allCases) { row in
                self.row(row, for: category)
                    .font(self.theme.fonts.body)
                    .padding(.vertical, Constants.rowVerticalPadding)
            }
        }
    }

    /// Card row by its kind
    @ViewBuilder func row(_ row: Row, for category: LogCategory) -> some View {
        switch row {
        case .storage:
            self.toggle(Constants.recordKey, output: LogOutput.storage, for: category)

        case .console:
            self.toggle(Constants.consoleKey, output: LogOutput.console, for: category)

        case .clear:
            Button {
                self.clearingCategory = category
            } label: {
                Text(verbatim: Strings.text(Constants.clearKey))
                    .foregroundColor(self.theme.colors.levels.error)
                    .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
        }
    }

    /// Output toggle, its on color is the theme `accent`
    func toggle(_ key: String, output: LogOutput, for category: LogCategory) -> some View {
        return Toggle(isOn: self.binding(output, for: category)) {
            Text(verbatim: Strings.text(key))
                .foregroundColor(self.theme.colors.primaryText)
        }
        .tint(self.theme.colors.accent)
    }

    /// Toggle binding that reads and writes the logger setting directly
    func binding(_ output: LogOutput, for category: LogCategory) -> Binding<Bool> {
        return Binding(
            get: { return self.model.isEnabled(output, for: category) },
            set: { self.model.setEnabled($0, output: output, for: category) }
        )
    }

    /// Confirmation presentation binding, dismissing it resets the category
    var isConfirmationPresented: Binding<Bool> {
        return Binding(
            get: { return self.clearingCategory != nil },
            set: { isPresented in
                if isPresented == false {
                    self.clearingCategory = nil
                }
            }
        )
    }

    /// Reloads categories and counts, showing an error above the cards
    func reload() async {
        do {
            try await self.model.reload()
            self.errorText = nil
        } catch {
            self.errorText = error.localizedDescription
        }
    }

    /// Clears the selected category, showing an error above the cards
    func clearSelectedCategory() {
        guard let category = self.clearingCategory else {
            return
        }

        Task {
            do {
                try await self.model.clear(category: category)
                self.errorText = nil
            } catch {
                self.errorText = error.localizedDescription
            }
        }
    }
}

// MARK: - Constants

private extension SettingsScreen {
    enum Constants {
        /// Screen title key
        static let titleKey = "settings.title"

        /// Write toggle key
        static let recordKey = "settings.record"

        /// Console output toggle key
        static let consoleKey = "settings.console"

        /// Clear category key
        static let clearKey = "settings.clear"

        /// Clear confirmation message key
        static let clearConfirmKey = "settings.clear.confirm"

        /// Clear confirmation title key
        static let clearTitleKey = "settings.clear.title"

        /// Confirmation cancel button key
        static let cancelKey = "alert.cancel"

        /// Confirmation clear button key
        static let clearActionKey = "alert.clear"

        /// Storage card title key
        static let storageKey = "settings.storage"

        /// Entry age row key
        static let ageKey = "settings.storage.age"

        /// Log size row key
        static let sizeKey = "settings.storage.size"

        /// Display card title key
        static let displayKey = "settings.display"

        /// Time zone row key
        static let timeZoneKey = "settings.timeZone"

        /// Picker menu icon
        static let chevronImage = "chevron.up.chevron.down"

        /// Spacing between the label and the value of a picker row
        static let pickerSpacing: CGFloat = 12

        /// Spacing between the value and the menu icon
        static let chevronSpacing: CGFloat = 4

        /// Used space caption offset from the rows
        static let usedTopPadding: CGFloat = 4

        /// Spacing between cards
        static let spacing: CGFloat = 12

        /// Screen edge margins
        static let horizontalInset: CGFloat = 16

        /// First card offset from the navigation bar
        static let topInset: CGFloat = 8

        /// Bottom offset of the last card
        static let bottomInset: CGFloat = 16

        /// Row vertical padding
        static let rowVerticalPadding: CGFloat = 11
    }
}

// MARK: - Previews

#if DEBUG
struct SettingsScreen_Previews: PreviewProvider {
    /// In-memory logger with entries in three categories
    private static let store: Moth = {
        let store = Moth(
            configuration: Moth.Configuration(
                storage: Moth.Storage.inMemory(limit: Constants.storageLimit),
                sinks: []
            )
        )

        for index in 0..<Constants.entryCount {
            store.info(String(index), category: LogCategory.network)
        }

        store.info(Constants.message, category: LogCategory.analytics)

        return store
    }()

    static var previews: some View {
        return ForEach(MothTheme.previewVariants, id: \.name) { variant in
            NavigationView {
                SettingsScreen(
                    store: SettingsScreen_Previews.store,
                    timeZone: Binding.constant(TimeZone.current)
                )
            }
            .mothTheme(variant.theme)
            .preferredColorScheme(variant.scheme)
            .previewDisplayName(variant.name)
        }
    }
}

private extension SettingsScreen_Previews {
    enum Constants {
        /// Preview storage limit
        static let storageLimit = 100

        /// Number of network entries in the preview
        static let entryCount = 3

        /// Analytics message
        static let message = "Event app_open"
    }
}
#endif
#endif
