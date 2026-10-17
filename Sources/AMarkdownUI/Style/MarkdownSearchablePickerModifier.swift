//
//  MarkdownSearchablePickerModifier.swift
//  MarkdownUI
//
import SwiftUI

// MARK: - Field Configuration for Style Layer

@MainActor
public struct MarkdownSearchablePickerFieldConfiguration {
    public let placeholder: String
    public let selectedLabel: String?
    public let isSelected: Bool
    public let isDisabled: Bool
    public let isSearching: Bool
    public let onTap: () -> Void

    public init(
        placeholder: String,
        selectedLabel: String?,
        isSelected: Bool,
        isDisabled: Bool,
        isSearching: Bool,
        onTap: @escaping () -> Void
    ) {
        self.placeholder = placeholder
        self.selectedLabel = selectedLabel
        self.isSelected = isSelected
        self.isDisabled = isDisabled
        self.isSearching = isSearching
        self.onTap = onTap
    }
}

// MARK: - Custom Renderer for Consuming Apps

public typealias MarkdownSearchablePickerCustomRenderer = @MainActor (MarkdownSearchablePickerFieldConfiguration) -> AnyView

public struct MarkdownSearchablePickerCustomRendererKey: EnvironmentKey {
    public static let defaultValue: MarkdownSearchablePickerCustomRenderer? = nil
}

public extension EnvironmentValues {
    var markdownSearchablePickerCustomRenderer: MarkdownSearchablePickerCustomRenderer? {
        get { self[MarkdownSearchablePickerCustomRendererKey.self] }
        set { self[MarkdownSearchablePickerCustomRendererKey.self] = newValue }
    }
}

// MARK: - Field Presentation View (Style Layer)

@MainActor
public struct MarkdownSearchablePickerPresentationView: View {
    public let configuration: MarkdownSearchablePickerFieldConfiguration

    @Environment(\.markdownSearchablePickerCustomRenderer) private var customRenderer
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette

    public init(configuration: MarkdownSearchablePickerFieldConfiguration) {
        self.configuration = configuration
    }

    public var body: some View {
        if let customRenderer {
            customRenderer(configuration)
        } else {
            defaultFieldPresentation
        }
    }

    @ViewBuilder
    private var defaultFieldPresentation: some View {
        Button {
            guard !configuration.isDisabled else { return }
            configuration.onTap()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(colorPalette.color(for: .secondary))

                if let label = configuration.selectedLabel, !label.isEmpty {
                    Text(label)
                        .font(fontPalette.font(for: .body))
                        .foregroundStyle(colorPalette.color(for: .primary))
                        .lineLimit(1...2)
                } else {
                    Text(configuration.placeholder)
                        .font(fontPalette.font(for: .body))
                        .foregroundStyle(colorPalette.color(for: .secondary).opacity(0.8))
                        .lineLimit(1...2)
                }

                Spacer()

                if configuration.isSearching {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(colorPalette.color(for: .secondary))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(colorPalette.color(for: .cardBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
            )
            .opacity(configuration.isDisabled ? 0.55 : 1.0)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(configuration.selectedLabel ?? configuration.placeholder)
        .accessibilityHint(configuration.selectedLabel == nil ? "Double tap to search and select an option" : "Double tap to change selection")
    }
}

// MARK: - Interactive Search Modal Sheet (Style Layer)

@MainActor
public struct MarkdownSearchablePickerSheetView: View {
    public let placeholder: String
    public let selectedId: String
    @Binding public var searchText: String
    public let options: [MarkdownPickerOption]
    public let isLoading: Bool
    public let onSelect: (MarkdownPickerOption) -> Void
    public let onDismiss: () -> Void

    @FocusState private var isSearchFocused: Bool
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette

    public init(
        placeholder: String,
        selectedId: String,
        searchText: Binding<String>,
        options: [MarkdownPickerOption],
        isLoading: Bool,
        onSelect: @escaping (MarkdownPickerOption) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.placeholder = placeholder
        self.selectedId = selectedId
        self._searchText = searchText
        self.options = options
        self.isLoading = isLoading
        self.onSelect = onSelect
        self.onDismiss = onDismiss
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search Input Field Bar
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(colorPalette.color(for: .secondary))

                    TextField(placeholder, text: $searchText)
                        .focused($isSearchFocused)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()

                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(colorPalette.color(for: .secondary))
                        }
                        .buttonStyle(.plain)
                    }

                    if isLoading {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(colorPalette.color(for: .cardBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Divider()

                // Results List
                if options.isEmpty && !isLoading {
                    VStack(spacing: 12) {
                        Spacer()
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 36))
                            .foregroundColor(colorPalette.color(for: .secondary).opacity(0.6))
                        Text(searchText.isEmpty ? "No options available" : "No results for \"\(searchText)\"")
                            .font(fontPalette.font(for: .subheadline))
                            .foregroundColor(colorPalette.color(for: .secondary))
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(options) { option in
                            let isSelected = option.id == selectedId
                            Button {
                                onSelect(option)
                            } label: {
                                HStack {
                                    Text(option.label)
                                        .font(fontPalette.font(for: .body))
                                        .foregroundColor(isSelected ? colorPalette.color(for: .accent) : colorPalette.color(for: .primary))

                                    Spacer()

                                    if isSelected {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(colorPalette.color(for: .accent))
                                    }
                                }
                                .contentShape(Rectangle())
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                        }
                    }
                    #if os(iOS)
                    .listStyle(.insetGrouped)
                    #else
                    .listStyle(.inset)
                    #endif
                }
            }
            .navigationTitle(placeholder)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        onDismiss()
                    }
                }
            }
        }
        .frame(minWidth: 320, minHeight: 400)
        .onAppear {
            isSearchFocused = true
        }
    }
}

// MARK: - Container Modifier (Label, Error, Notes Chrome)

@MainActor
public struct MarkdownSearchablePickerModifier<Notes: View>: ViewModifier {
    let config: SearchablePickerConfig
    let full: Bool
    let style: MarkdownInput.InputStyle
    private let notes: Notes

    @Environment(\.markdownInputError) private var error
    @Environment(\.markdownInputLabel) private var label
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownSizePalette) private var sizePalette
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownMaxInputWidth) private var maxInputWidth

    public init(
        config: SearchablePickerConfig,
        full: Bool = false,
        style: MarkdownInput.InputStyle = .default,
        @ViewBuilder notes: () -> Notes
    ) {
        self.config = config
        self.full = full
        self.style = style
        self.notes = notes()
    }

    private var hasError: Bool {
        error != nil
    }

    private var resolvedMaxWidth: CGFloat? {
        if full { return .infinity }
        switch layoutContext {
        case .vertical, .auto:
            guard let limit = maxInputWidth, !limit.isInfinite, limit > 0 else { return nil }
            return limit
        case .horizontal, .grid, .flex, .carousel:
            return nil
        }
    }

    public func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // Label
            if let label, !label.isEmpty {
                Text(label)
                    .font(fontPalette.font(for: .subheadline))
                    .foregroundStyle(colorPalette.color(for: .primary))
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Functional Content (Delegates presentation to Style Layer)
            content
                .frame(maxWidth: resolvedMaxWidth ?? (full ? .infinity : nil))

            // Error
            if let error {
                Text(error)
                    .font(fontPalette.font(for: .caption))
                    .foregroundColor(colorPalette.color(for: .red))
            }

            // Notes
            notes
                .font(fontPalette.font(for: .caption))
                .foregroundColor(colorPalette.color(for: .secondary))
                .lineSpacing(2)
                .padding(.top, 2)
        }
        .frame(maxWidth: resolvedMaxWidth, alignment: .leading)
        .animation(.easeInOut(duration: 0.15), value: hasError)
    }
}

public extension View {
    func markdownSearchablePickerStyle<Notes: View>(
        config: SearchablePickerConfig,
        full: Bool = false,
        style: MarkdownInput.InputStyle = .default,
        @ViewBuilder notes: () -> Notes
    ) -> some View {
        self.modifier(
            MarkdownSearchablePickerModifier(
                config: config,
                full: full,
                style: style,
                notes: notes
            )
        )
    }

    /// Allows consuming applications to completely customize how searchable picker field targets render across the document.
    func markdownSearchablePickerCustomStyle(
        @ViewBuilder renderer: @escaping @MainActor (MarkdownSearchablePickerFieldConfiguration) -> some View
    ) -> some View {
        self.environment(\.markdownSearchablePickerCustomRenderer) { config in
            AnyView(renderer(config))
        }
    }
}
