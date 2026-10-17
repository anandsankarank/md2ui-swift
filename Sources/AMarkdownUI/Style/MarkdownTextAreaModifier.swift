//
//  MarkdownTextAreaModifier.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/4/26.
//

import SwiftUI

@MainActor
public struct MarkdownTextAreaModifier<Notes: View>: ViewModifier {
    let placeholder: String?
    let full: Bool
    private let notes: Notes

    public init(
        placeholder: String? = nil,
        full: Bool = false,
        @ViewBuilder notes: () -> Notes
    ) {
        self.placeholder = placeholder
        self.full = full
        self.notes = notes()
    }

    public func body(content: Content) -> some View {
        MarkdownTextAreaChrome(
            placeholder: placeholder,
            full: full,
            content: content,
        ) {
            notes
        }
    }
}

private struct MarkdownTextAreaChrome<Content: View, Notes:View>: View {
    let content: Content
    let placeholder: String?
    let full: Bool
    private let notes: Notes

    @Environment(\.markdownInputError) private var error
    @Environment(\.markdownValue) private var value
    @Environment(\.markdownInputLabel) private var label
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownSizePalette) private var sizePalette
    @Environment(\.markdownIsDarkBackground) private var isDarkBackground
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownMaxInputWidth) private var maxInputWidth
    @FocusState private var isFocused: Bool

    public init(
        placeholder: String? = nil,
        full: Bool = false,
        content: Content,
        @ViewBuilder notes: () -> Notes
    ) {
        self.placeholder = placeholder
        self.full = full
        self.content = content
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

    // Textarea height is a style/palette concern (like corner radius or border width),
    // not something markdown content authors — override via markdownSizePalette(...).
    // Fixed, not a minimum: the box doesn't grow as the user types past it — TextEditor
    // scrolls its own content internally once it exceeds this height.
    private var fixedHeight: CGFloat {
        sizePalette.size(for: .defaultTextAreaMinHeight)
    }

    private var shouldShowPlaceholder: Bool {
        guard let placeholder, !placeholder.isEmpty else { return false }
        return value?.wrappedValue.stringValue.isEmpty ?? true
    }


    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label {
                Text(label)
                    .font(fontPalette.font(for: .subheadline))
                    .foregroundStyle(isDarkBackground ? .white : colorPalette.color(for: .primary))
                    .fixedSize(horizontal: false, vertical: true)
            }

            ZStack(alignment: .topLeading) {
                // Placeholder layer
                if shouldShowPlaceholder {
                    Text(placeholder ?? "")
                        .font(fontPalette.font(for: .body))
                        .foregroundStyle(isDarkBackground ? Color.white.opacity(0.6) : colorPalette.color(for: .secondary))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                }

                content
                    .font(fontPalette.font(for: .body))
                    .focused($isFocused)
                    .foregroundStyle(isDarkBackground ? .white : colorPalette.color(for: .primary))
                    .scrollContentBackground(.hidden)
            }
            .frame(height: fixedHeight)
            .frame(maxWidth: full ? .infinity : nil)
            .markdownPadding(.horizontal, sizePalette.size(for: .defaultHorizontalPadding))
            .markdownPadding(.vertical, sizePalette.size(for: .defaultVerticalPadding))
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
        .animation(.easeInOut(duration: 0.15), value: isFocused)
    }

    private var borderColor: Color {
        if hasError { return colorPalette.color(for: .red) }
        if isFocused { return colorPalette.color(for: .accent) }
        if isDarkBackground { return Color.white.opacity(0.3) }
        return .clear
    }
}

// MARK: - View Extensions

extension View {
    public func markdownTextAreaStyle<Notes: View>(
        placeholder: String? = nil,
        full: Bool = false,
        @ViewBuilder notes: () -> Notes
    ) -> some View {
        self.modifier(
            MarkdownTextAreaModifier(
                placeholder: placeholder,
                full: full,
                notes: notes
            )
        )
    }
}
