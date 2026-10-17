//
//  MarkdownSingleSelectionStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/20/26.
//

import SwiftUI

struct MarkdownSingleSelectionStyle: ButtonStyle {
    @Environment(\.markdownSizePalette) private var sizePalette
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownIsSelected) private var isSelected
    @Environment(\.markdownIsLastElementInTheGroup) private var isLast
    @Environment(\.markdownInputError) private var errorMessage
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownMaxInputWidth) private var maxInputWidth
    let style: MarkdownInput.SingleSelectionStyle
    let full: Bool

    private var hasError: Bool { errorMessage != nil }

    func makeBody(configuration: Self.Configuration) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            decorateBorder(style: style, full: full) {
                HStack(spacing: 8) {
                    Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                        .foregroundStyle(isSelected ? Color.accentColor : hasError ? Color.red : Color.secondary)
                        .accessibilityHidden(true)
                    configuration.label
                }
                .accessibilityValue(isSelected ? "selected" : "not selected")
            }
            .contentShape(Rectangle())

            if isLast, let message = errorMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(Color.red)
            }
        }
    }

    @ViewBuilder
    func decorateBorder<Container: View>(style: MarkdownInput.SingleSelectionStyle, full: Bool, container: () -> Container) -> some View {
        switch style {
        case .card:
            let resolvedMaxWidth: CGFloat? = {
                if full { return .infinity }
                switch layoutContext {
                case .vertical, .auto:
                    guard let limit = maxInputWidth, !limit.isInfinite, limit > 0 else { return nil }
                    return limit
                case .horizontal, .grid, .flex, .carousel:
                    return nil
                }
            }()
            container()
                .markdownPadding(sizePalette.size(for: .sm))
                .frame(maxWidth: resolvedMaxWidth, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: sizePalette.size(for: .defaultCornerRadius))
                        .fill(colorPalette.color(for: .cardBackground))
                )
                .clipShape(RoundedRectangle(cornerRadius: sizePalette.size(for: .defaultCornerRadius)))
                .overlay(
                    RoundedRectangle(cornerRadius: sizePalette.size(for: .defaultCornerRadius))
                        .stroke(
                            hasError ? Color.red : colorPalette.color(for: .border),
                            lineWidth: hasError ? max(sizePalette.size(for: .defaultBorderWidth), 1.5) : sizePalette.size(for: .defaultBorderWidth),
                        ))
                .shadow(
                    color: colorPalette.color(for: .shadow),
                    radius: sizePalette.size(for: .defaultShadowRadius),
                    x: 0,
                    y: 2,
                )
        default:
            container()
        }
    }
}

extension View {
    public func markdownSingleSelectionStyle(
        style: MarkdownInput.SingleSelectionStyle,
        full: Bool,
    ) -> some View {
        self.buttonStyle(
            MarkdownSingleSelectionStyle(
                style: style,
                full: full,
            )
        )
    }
}
