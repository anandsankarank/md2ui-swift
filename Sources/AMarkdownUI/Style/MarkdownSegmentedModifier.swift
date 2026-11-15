//
//  MarkdownSegmentedModifier.swift
//  MarkdownUI
//
import SwiftUI

// MARK: - Configuration

public struct MarkdownSegmentedConfiguration: Sendable {
    public let options: [String]
    public let selection: Binding<String>
    public let style: MarkdownInput.InputStyle

    public init(options: [String], selection: Binding<String>, style: MarkdownInput.InputStyle = .default) {
        self.options = options
        self.selection = selection
        self.style = style
    }
}

// MARK: - Custom Renderer for Consuming Apps

public typealias MarkdownSegmentedCustomRenderer = @MainActor (MarkdownSegmentedConfiguration) -> AnyView

public struct MarkdownSegmentedCustomRendererKey: EnvironmentKey {
    public static let defaultValue: MarkdownSegmentedCustomRenderer? = nil
}

extension EnvironmentValues {
    public var markdownSegmentedCustomRenderer: MarkdownSegmentedCustomRenderer? {
        get { self[MarkdownSegmentedCustomRendererKey.self] }
        set { self[MarkdownSegmentedCustomRendererKey.self] = newValue }
    }
}

// MARK: - Presentation View (Style Layer)

@MainActor
public struct MarkdownSegmentedPresentationView: View {
    public let configuration: MarkdownSegmentedConfiguration

    @Environment(\.markdownSegmentedCustomRenderer) private var customRenderer
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownFontPalette) private var fontPalette

    public init(configuration: MarkdownSegmentedConfiguration) {
        self.configuration = configuration
    }

    public var body: some View {
        if let customRenderer {
            customRenderer(configuration)
        } else {
            defaultPresentation
        }
    }

    @ViewBuilder
    private var defaultPresentation: some View {
        let styleName = configuration.style.rawValue.lowercased()
        switch styleName {
        case "chip", "chips", "pill", "pills", "capsule":
            chipPresentation
        case "menu", "dropdown", "pulldown":
            menuPresentation
        default:
            segmentedPresentation
        }
    }

    // A hand-rolled replacement for `.pickerStyle(.segmented)`: the native UISegmentedControl
    // backing that style does not reliably scale its label font with Dynamic Type and has no
    // way to wrap/grow once a segment's text no longer fits its fixed-width slot — both are
    // platform limitations, not something a `.font()` modifier on the inner `Text` can fix.
    // This reproduces the same pill-container-with-selected-segment look using plain `Text`
    // and `Button`s, which scale and wrap normally.
    @ViewBuilder
    private var segmentedPresentation: some View {
        HStack(spacing: 2) {
            ForEach(configuration.options, id: \.self) { option in
                let isSelected = configuration.selection.wrappedValue == option
                Button {
                    configuration.selection.wrappedValue = option
                } label: {
                    Text(option)
                        .font((fontPalette.font(for: .footnote) ?? .footnote).weight(.medium))
                        .lineLimit(option.contains(" ") || option.contains("-") ? 2 : 1)
                        .minimumScaleFactor(0.5)
                        .allowsTightening(true)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(isSelected ? colorPalette.color(for: .cardBackground) : Color.clear)
                        )
                        .foregroundColor(isSelected ? colorPalette.color(for: .primary) : colorPalette.color(for: .secondary))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                .accessibilityAction(named: "Select \(option)") {
                    configuration.selection.wrappedValue = option
                }
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.12))
        )
    }

    @ViewBuilder
    private var chipPresentation: some View {
        MarkdownFlowLayout(spacing: 8) {
            ForEach(configuration.options, id: \.self) { option in
                let isSelected = configuration.selection.wrappedValue == option
                Button {
                    configuration.selection.wrappedValue = option
                } label: {
                    HStack(spacing: 5) {
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                        }
                        Text(option)
                            .font(fontPalette.font(for: .subheadline))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(isSelected ? colorPalette.color(for: .accent).opacity(0.18) : colorPalette.color(for: .cardBackground))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isSelected ? colorPalette.color(for: .accent) : Color.secondary.opacity(0.25),
                                lineWidth: isSelected ? 1.5 : 1
                            )
                    )
                    .foregroundColor(isSelected ? colorPalette.color(for: .accent) : colorPalette.color(for: .primary))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                .accessibilityAction(named: "Select \(option)") {
                    configuration.selection.wrappedValue = option
                }
            }
        }
    }

    @ViewBuilder
    private var menuPresentation: some View {
        let current = configuration.selection.wrappedValue.isEmpty ? (configuration.options.first ?? "") : configuration.selection.wrappedValue
        Menu {
            ForEach(configuration.options, id: \.self) { option in
                Button {
                    configuration.selection.wrappedValue = option
                } label: {
                    if configuration.selection.wrappedValue == option {
                        Label(option, systemImage: "checkmark")
                    } else {
                        Text(option)
                    }
                }
            }
        } label: {
            HStack {
                Text(current)
                    .font(fontPalette.font(for: .body))
                    .foregroundStyle(colorPalette.color(for: .primary))
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(colorPalette.color(for: .secondary))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(colorPalette.color(for: .cardBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
            )
        }
    }
}

// MARK: - Container Modifier (Label, Error, Notes Chrome)

@MainActor
public struct MarkdownSegmentedModifier<Notes: View>: ViewModifier {
    let config: SegmentedConfig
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
        config: SegmentedConfig,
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

extension View {
    public func markdownSegmentedStyle<Notes: View>(
        config: SegmentedConfig,
        full: Bool = false,
        style: MarkdownInput.InputStyle = .default,
        @ViewBuilder notes: () -> Notes
    ) -> some View {
        self.modifier(
            MarkdownSegmentedModifier(
                config: config,
                full: full,
                style: style,
                notes: notes
            )
        )
    }

    /// Allows consuming applications to completely customize how segmented/option inputs render across the document.
    public func markdownSegmentedCustomStyle(
        @ViewBuilder renderer: @escaping @MainActor (MarkdownSegmentedConfiguration) -> some View
    ) -> some View {
        self.environment(\.markdownSegmentedCustomRenderer) { config in
            AnyView(renderer(config))
        }
    }
}
