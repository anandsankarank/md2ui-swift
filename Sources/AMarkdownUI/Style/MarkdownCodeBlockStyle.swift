//
//  MarkdownCodeBlockStyle.swift
//  MarkdownUI
//

import SwiftUI

struct MarkdownCodeBlockStyle: ViewModifier {
    @Environment(\.markdownMaxParagraphWidth) private var maxParagraphWidth
    let language: String?

    func body(content: Content) -> some View {
        // The language badge sits in normal vertical flow above the scrollable code (not as
        // a floating overlay) so it can never collide with the first line of code once either
        // the badge's or the code's font grows at larger Dynamic Type sizes.
        VStack(alignment: .trailing, spacing: 0) {
            if let language, !language.isEmpty {
                Text(language)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .markdownPadding(.horizontal, 6)
                    .markdownPadding(.vertical, 2)
                    .background(Capsule().fill(Color.secondary.opacity(0.15)))
                    .markdownPadding([.top, .trailing], 6)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                content
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .markdownPadding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: maxParagraphWidth)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.1))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
        )
        .markdownIgnoreInContainerSizing(true)
    }
}

extension View {
    /// Applies the default code-block decoration (monospaced font, scrollable container,
    /// rounded background, border, and language badge).
    /// Call this inside a custom `.markdownBlockStyle` closure to build on top of
    /// the default rendering while only changing what you need.
    public func markdownCodeBlock(language: String?) -> some View {
        self.modifier(MarkdownCodeBlockStyle(language: language))
    }
}
