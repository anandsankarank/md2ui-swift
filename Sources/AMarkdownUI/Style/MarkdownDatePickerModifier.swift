//
//  MarkdownDatePickerModifier.swift
//  MarkdownUI
//
import SwiftUI

@MainActor
public struct MarkdownDatePickerModifier<Notes: View>: ViewModifier {
    let config: DatePickerConfig
    let full: Bool
    private let notes: Notes

    @Environment(\.markdownInputError) private var error
    @Environment(\.markdownInputLabel) private var label
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownSizePalette) private var sizePalette
    @Environment(\.markdownIsDarkBackground) private var isDarkBackground
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownMaxInputWidth) private var maxInputWidth

    public init(
        config: DatePickerConfig,
        full: Bool = false,
        @ViewBuilder notes: () -> Notes
    ) {
        self.config = config
        self.full = full
        self.notes = notes()
    }

    private var hasError: Bool { error != nil }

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
            if let label {
                Text(label)
                    .font(fontPalette.font(for: .subheadline))
                    .foregroundStyle(isDarkBackground ? .white : colorPalette.color(for: .primary))
                    .fixedSize(horizontal: false, vertical: true)
            }

            content
                .markdownPadding(.horizontal, sizePalette.size(for: .defaultHorizontalPadding))
                .markdownPadding(.vertical, sizePalette.size(for: .defaultVerticalPadding))
                .frame(maxWidth: resolvedMaxWidth ?? (full ? .infinity : nil), alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: sizePalette.size(for: .defaultCornerRadius))
                        .fill(.ultraThinMaterial)
                )
                .background(
                    RoundedRectangle(cornerRadius: sizePalette.size(for: .defaultCornerRadius))
                        .fill(isDarkBackground ? Color.white.opacity(0.1) : colorPalette.color(for: .shadow))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: sizePalette.size(for: .defaultCornerRadius))
                        .stroke(
                            borderColor,
                            lineWidth: sizePalette.size(for: .defaultBorderWidth)
                        )
                )

            if let error {
                Text(error)
                    .font(fontPalette.font(for: .caption))
                    .foregroundColor(colorPalette.color(for: .red))
            }

            notes
                .font(fontPalette.font(for: .caption))
                .foregroundColor(isDarkBackground ? Color.white.opacity(0.75) : colorPalette.color(for: .secondary))
                .lineSpacing(2)
                .padding(.top, 2)
        }
        .frame(maxWidth: resolvedMaxWidth, alignment: .leading)
        .animation(.easeInOut(duration: 0.15), value: hasError)
    }

    private var borderColor: Color {
        if hasError { return colorPalette.color(for: .red) }
        if isDarkBackground { return Color.white.opacity(0.3) }
        return .clear
    }
}

// MARK: - View Extension

extension View {
    public func markdownDatePickerStyle<Notes: View>(
        config: DatePickerConfig,
        full: Bool = false,
        @ViewBuilder notes: () -> Notes
    ) -> some View {
        self.modifier(
            MarkdownDatePickerModifier(
                config: config,
                full: full,
                notes: notes
            )
        )
    }
}
