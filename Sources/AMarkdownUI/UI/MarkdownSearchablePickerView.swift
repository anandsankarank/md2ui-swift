//
//  MarkdownSearchablePickerView.swift
//  MarkdownUI
//
import SwiftUI

/// Pure functional SwiftUI view for searchable picker selection.
/// Strictly contains NO decoration, borders, error chrome, or custom container padding.
/// All visual presentation (field chrome, icons, modal search list) is delegated to the Style layer.
public struct MarkdownSearchablePickerView: View {
    public let input: MarkdownInput
    public let config: SearchablePickerConfig

    @Environment(\.markdownValueById) private var valuesById
    @Environment(\.markdownInputErrors) private var inputErrors
    @Environment(\.markdownSearchOptionsProviders) private var searchProviders
    @Environment(\.markdownSearchablePickerConfiguration) private var searchConfig
    @Environment(\.isEnabled) private var isEnabled

    @State private var isPresented: Bool = false
    @State private var searchText: String = ""
    @State private var remoteOptions: [MarkdownPickerOption] = []
    @State private var isSearching: Bool = false
    @State private var searchTask: Task<Void, Never>? = nil

    public init(input: MarkdownInput, config: SearchablePickerConfig) {
        self.input = input
        self.config = config
    }

    private var selectedId: String {
        valuesById.wrappedValue[input.id]?.stringValue ?? ""
    }

    private var selectedLabel: String? {
        if let explicit = valuesById.wrappedValue["\(input.id)_label"]?.stringValue, !explicit.isEmpty {
            return explicit
        }
        if !selectedId.isEmpty {
            if let match = resolvedOptions.first(where: { $0.id == selectedId }) {
                return match.label
            }
            return selectedId
        }
        return nil
    }

    private var hasRemoteProvider: Bool {
        searchProviders[config.optionsKey] != nil
    }

    private var localOptions: [MarkdownPickerOption] {
        guard let varVal = valuesById.wrappedValue[config.optionsKey] else {
            return []
        }
        guard case .array(let items) = varVal else {
            return []
        }
        let allOptions: [MarkdownPickerOption] = items.compactMap { item in
            switch item {
            case .object(let dict):
                let id = dict["id"]?.stringValue
                    ?? dict["value"]?.stringValue
                    ?? dict["key"]?.stringValue
                    ?? ""
                let label = dict["label"]?.stringValue
                    ?? dict["name"]?.stringValue
                    ?? dict["title"]?.stringValue
                    ?? id
                guard !id.isEmpty else { return nil }
                return MarkdownPickerOption(id: id, label: label)
            case .string(let s):
                guard !s.isEmpty else { return nil }
                return MarkdownPickerOption(id: s, label: s)
            default:
                let s = item.stringValue
                guard !s.isEmpty else { return nil }
                return MarkdownPickerOption(id: s, label: item.displayValue)
            }
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty {
            return allOptions
        }
        return allOptions.filter {
            $0.label.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query)
        }
    }

    private var resolvedOptions: [MarkdownPickerOption] {
        if hasRemoteProvider {
            return remoteOptions
        } else {
            return localOptions
        }
    }

    public var body: some View {
        let fieldConfig = MarkdownSearchablePickerFieldConfiguration(
            placeholder: config.placeholder,
            selectedLabel: selectedLabel,
            isSelected: !selectedId.isEmpty,
            isDisabled: !isEnabled || input.isDisabled,
            isSearching: isSearching,
            onTap: {
                isPresented = true
            }
        )

        MarkdownSearchablePickerPresentationView(configuration: fieldConfig)
            .sheet(isPresented: $isPresented) {
                MarkdownSearchablePickerSheetView(
                    placeholder: config.placeholder,
                    selectedId: selectedId,
                    searchText: $searchText,
                    options: resolvedOptions,
                    isLoading: isSearching,
                    onSelect: { option in
                        commitSelection(option)
                    },
                    onDismiss: {
                        isPresented = false
                    }
                )
            }
            .onChange(of: isPresented) { presented in
                if presented {
                    searchText = ""
                    triggerSearch(query: "")
                } else {
                    searchTask?.cancel()
                }
            }
            .onChange(of: searchText) { newQuery in
                triggerSearch(query: newQuery)
            }
    }

    private func triggerSearch(query: String) {
        guard let provider = searchProviders[config.optionsKey] else {
            // Local filtering is synchronous and automatic via localOptions
            return
        }

        searchTask?.cancel()
        searchTask = Task { @MainActor in
            let debounce = searchConfig.debounceDuration
            if debounce > .zero {
                try? await Task.sleep(for: debounce)
            }
            guard !Task.isCancelled else { return }

            isSearching = true
            defer { isSearching = false }

            do {
                let results = try await provider(query)
                guard !Task.isCancelled else { return }
                self.remoteOptions = results
            } catch {
                guard !Task.isCancelled else { return }
                self.remoteOptions = []
            }
        }
    }

    private func commitSelection(_ option: MarkdownPickerOption) {
        valuesById.wrappedValue[input.id] = .string(option.id)
        valuesById.wrappedValue["\(input.id)_label"] = .string(option.label)
        inputErrors.wrappedValue.removeValue(forKey: input.id)
        isPresented = false
    }
}
