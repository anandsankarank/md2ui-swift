//
//  MarkdownParagraphStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/23/26.
//

import SwiftUI

// Reads the parent block type, group alignment, and max paragraph width from the environment.
// Clamps paragraphs to 65–75 characters per line (default 720pt) for optimal typographic readability.
struct MarkdownParagraphStyle: ViewModifier {
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownParentBlockType) private var parentBlockType
    @Environment(\.markdownGroupAlignment) private var groupAlignment
    @Environment(\.markdownMaxParagraphWidth) private var maxParagraphWidth

    func body(content: Content) -> some View {
        let textAlignment: TextAlignment = {
            if case .button(let style, _) = parentBlockType {
                switch style {
                case .ghost, .plain: return .leading
                default: return .center
                }
            }
            if case .group = parentBlockType {
                return groupAlignment
            }
            return .leading
        }()

        let maxWidth: CGFloat? = {
            guard let limit = maxParagraphWidth, !limit.isInfinite, limit > 0 else { return nil }
            switch layoutContext {
            case .vertical:
                // Interactive controls hug their label bounds
                if case .button = parentBlockType { return nil }
                return limit
            case .horizontal, .flex, .grid, .auto, .carousel:
                return nil
            }
        }()

        if let maxWidth {
            content
                .frame(maxWidth: maxWidth, alignment: textAlignment.frameAlignment)
                .multilineTextAlignment(textAlignment)
                .font(.body)
                .lineSpacing(4)
        } else {
            content
                .multilineTextAlignment(textAlignment)
                .font(.body)
                .lineSpacing(4)
        }
    }
}

extension View {
    func markdownParagraph() -> some View {
        self.modifier(MarkdownParagraphStyle())
    }
}
