//
//  MarkdownTextFieldStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/3/26.
//

import SwiftUI

@MainActor
public struct MarkdownTextFieldStyle<Content: View>: TextFieldStyle {
    let full: Bool
    private let content: Content

    public init(
        full: Bool,
        @ViewBuilder content: () -> Content,
    ) {
        self.full = full
        self.content = content()
    }

    public func _body(configuration: TextField<Self._Label>) -> some View {
        MarkdownTextFieldChrome(
            full: full,
            configuration: configuration,
        ) {
            content
        }
    }
}

private struct MarkdownTextFieldChrome<Label: View, Content:View>: View {
    let full: Bool
    let configuration: TextField<Label>
    private let notes: Content

    public init(
        full: Bool,
        configuration: TextField<Label>,
        @ViewBuilder notes: () -> Content,
    ) {
        self.full = full
        self.configuration = configuration
        self.notes = notes()
    }
    @Environment(\.markdownInputError) private var error
    @Environment(\.markdownInputLabel) private var label
    @Environment(\.markdownFontPalette) private var fontPalette
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownSizePalette) private var sizePalette
    @Environment(\.markdownIsDarkBackground) private var isDarkBackground
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownMaxInputWidth) private var maxInputWidth
    @FocusState private var isFocused: Bool

    private var hasError: Bool {
        error != nil
    }

    private var resolvedMaxWidth: CGFloat? {
        if full { return .infinity }
        switch layoutContext {
        case .vertical, .auto:
            guard let limit = maxInputWidth, !limit.isInfinite, limit > 0 else { return nil }
            return limit
        case .horizontal:
            return .infinity
        case .grid, .flex, .carousel:
            return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label {
                Text(label)
                    .font(fontPalette.font(for: .subheadline))
                    .foregroundStyle(isDarkBackground ? .white : colorPalette.color(for: .primary))
                    .fixedSize(horizontal: false, vertical: true)
            }
            configuration
                .font(fontPalette.font(for: .body))
                .focused($isFocused)
                .foregroundStyle(isDarkBackground ? .white : colorPalette.color(for: .primary))
                .colorScheme(isDarkBackground ? .dark : .light)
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
                    RoundedRectangle(
                        cornerRadius: sizePalette.size(for: .defaultCornerRadius),
                    )
                    .stroke(
                        borderColor,
                        lineWidth: sizePalette.size(for: .defaultBorderWidth),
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

extension View {
    public func markdownTextFieldStyle<Content: View>(
        full: Bool,
        @ViewBuilder content: () -> Content,
    ) -> some View {
        self.textFieldStyle(
            MarkdownTextFieldStyle(
                full: full,
                content: content,
            )
        )
    }
}
