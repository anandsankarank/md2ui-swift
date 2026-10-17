//
//  MarkdownToggleModifier.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/5/26.
//

import SwiftUI

@MainActor
public struct MarkdownToggleStyle<Notes: View>: ToggleStyle {
    let full: Bool
    let style: MarkdownInput.InputStyle
    private let notes: Notes

    @Environment(\.markdownInputError) private var error
    @Environment(\.markdownInputLabel) private var customLabel
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownSizePalette) private var sizePalette
    @Environment(\.markdownIsDarkBackground) private var isDarkBackground
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownMaxInputWidth) private var maxInputWidth
    @Environment(\.markdownToggleStrikethroughOnCompletion) private var strikethroughOnCompletion

    public init(
        full: Bool = false,
        style: MarkdownInput.InputStyle = .default,
        @ViewBuilder notes: () -> Notes
    ) {
        self.full = full
        self.style = style
        self.notes = notes()
    }

    public init(
        full: Bool = false,
        @ViewBuilder notes: () -> Notes
    ) {
        self.init(full: full, style: .default, notes: notes)
    }

    private var hasError: Bool {
        error != nil
    }

    private var isPlainOrGhost: Bool {
        let name = style.rawValue.lowercased()
        return name == "plain" || name == "ghost"
    }

    private var isTrailing: Bool {
        let name = style.rawValue.lowercased()
        return name == "trailing"
    }

    private var isCheckbox: Bool {
        let name = style.rawValue.lowercased()
        return name == "checkbox"
    }

    @ViewBuilder
    private func toggleControl(configuration: Configuration) -> some View {
        if isCheckbox {
            #if os(macOS)
            Toggle("", isOn: configuration.$isOn)
                .labelsHidden()
                .toggleStyle(.checkbox)
            #else
            Button {
                configuration.isOn.toggle()
            } label: {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(fontPalette.font(for: .title3))
                    .foregroundStyle(configuration.isOn ? colorPalette.color(for: .primary) : colorPalette.color(for: .secondary))
            }
            .buttonStyle(.plain)
            #endif
        } else {
            Toggle("", isOn: configuration.$isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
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

    public func makeBody(configuration: Configuration) -> some View {
        let hasNotes = !(notes is EmptyView)
        let isLabelFromNotes = (customLabel == nil || customLabel?.isEmpty == true) && hasNotes

        VStack(alignment: .leading, spacing: 6) {
            // Interactive Container (Toggle + Text)
            HStack(alignment: .center, spacing: 10) {
                if !isTrailing {
                    toggleControl(configuration: configuration)
                }

                // Tapping this text toggles the switch natively
                Button {
                    configuration.isOn.toggle()
                } label: {
                    HStack(spacing: 8) {
                        // Priority: Custom Environment Label -> Body Notes -> Native Toggle Label
                        if let customLabel, !customLabel.isEmpty {
                            Text(customLabel)
                                .strikethrough(strikethroughOnCompletion && configuration.isOn, color: isDarkBackground ? Color.white.opacity(0.6) : colorPalette.color(for: .secondary))
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading)
                        } else if hasNotes {
                            notes
                                .strikethrough(strikethroughOnCompletion && configuration.isOn, color: isDarkBackground ? Color.white.opacity(0.6) : colorPalette.color(for: .secondary))
                        } else {
                            configuration.label
                        }

                        Spacer(minLength: 0)
                    }
                    .font(fontPalette.font(for: .subheadline))
                    .foregroundStyle((strikethroughOnCompletion && configuration.isOn)
                        ? (isDarkBackground ? Color.white.opacity(0.5) : colorPalette.color(for: .secondary))
                        : (isDarkBackground ? .white : colorPalette.color(for: .primary)))
                    .contentShape(Rectangle()) // Makes the whole empty area clickable
                }
                .buttonStyle(.plain)

                if isTrailing {
                    toggleControl(configuration: configuration)
                }
            }
            .markdownPadding(.horizontal, isPlainOrGhost ? 0 : sizePalette.size(for: .defaultHorizontalPadding))
            .markdownPadding(.vertical, isPlainOrGhost ? 2 : sizePalette.size(for: .defaultVerticalPadding))
            .frame(maxWidth: resolvedMaxWidth ?? (full ? .infinity : nil))
            .background(
                Group {
                    if !isPlainOrGhost {
                        RoundedRectangle(cornerRadius: sizePalette.size(for: .defaultCornerRadius))
                            .fill(.ultraThinMaterial)
                    }
                }
            )
            .background(
                Group {
                    if !isPlainOrGhost {
                        RoundedRectangle(cornerRadius: sizePalette.size(for: .defaultCornerRadius))
                            .fill(isDarkBackground ? Color.white.opacity(0.1) : colorPalette.color(for: .shadow))
                    }
                }
            )
            .overlay(
                Group {
                    if !isPlainOrGhost {
                        RoundedRectangle(cornerRadius: sizePalette.size(for: .defaultCornerRadius))
                            .stroke(
                                borderColor,
                                lineWidth: sizePalette.size(for: .defaultBorderWidth)
                            )
                    }
                }
            )
            // MARK: - Native VoiceOver Consolidation
            .accessibilityElement(children: .combine)
            .accessibilityValue(configuration.isOn ? "On" : "Off")
            .accessibilityHint(error ?? "")

            // Error message
            if let error {
                Text(error)
                    .font(fontPalette.font(for: .caption))
                    .foregroundColor(colorPalette.color(for: .red))
            }

            // Secondary Notes (only shown below if customLabel was also provided)
            if !isLabelFromNotes && hasNotes {
                notes
                    .font(fontPalette.font(for: .caption))
                    .foregroundColor(isDarkBackground ? Color.white.opacity(0.75) : colorPalette.color(for: .secondary))
                    .lineSpacing(2)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: resolvedMaxWidth, alignment: .leading)
        .animation(.easeInOut(duration: 0.15), value: hasError)
        .animation(.easeInOut(duration: 0.2), value: configuration.isOn)
    }

    private var borderColor: Color {
        if hasError { return colorPalette.color(for: .red) }
        if isDarkBackground { return Color.white.opacity(0.3) }
        return .clear
    }
}

// MARK: - Strikethrough-on-Completion Override

private struct MarkdownToggleStrikethroughOnCompletionKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether `MarkdownToggleStyle` strikes through its label/notes text once the toggle is
    /// switched on. Defaults to `false` (label is displayed as-is in on and off states).
    /// Set to `true` if a "completed task" look with strikethrough and dimming is explicitly desired.
    public var markdownToggleStrikethroughOnCompletion: Bool {
        get { self[MarkdownToggleStrikethroughOnCompletionKey.self] }
        set { self[MarkdownToggleStrikethroughOnCompletionKey.self] = newValue }
    }
}

extension View {
    /// Controls whether toggles rendered by `MarkdownToggleStyle` strike through their label text
    /// once switched on. Defaults to `false`. Pass `true` if a "completed task" strikethrough is desired.
    public func markdownToggleStrikethroughOnCompletion(_ enabled: Bool) -> some View {
        environment(\.markdownToggleStrikethroughOnCompletion, enabled)
    }
}

// MARK: - Extension

extension View {
    public func markdownToggleStyle<Notes: View>(
        full: Bool = false,
        style: MarkdownInput.InputStyle = .default,
        @ViewBuilder notes: () -> Notes
    ) -> some View {
        self.toggleStyle(
            MarkdownToggleStyle(
                full: full,
                style: style,
                notes: notes
            )
        )
    }
}
