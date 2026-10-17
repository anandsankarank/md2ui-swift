//
//  MarkdownListBlockView.swift
//  MarkdownUI
//

import SwiftUI

// MARK: - Recursive List Renderer

/// Renders any MarkdownListBlock (ordered or unordered) including nested sublists.
/// Each item's decoration (bullet / number marker) is owned by the blockStyle
/// so consuming apps can override it via .markdownBlockStyle { config in ... }
/// matching on .listItem(depth:index:).
struct MarkdownListBlockView: View {
    let block: MarkdownListBlock
    let depth: Int
    @Environment(\.markdownBlockStyle) private var blockStyle
    init(block: MarkdownListBlock, depth: Int = 0) {
        self.block = block
        self.depth = depth
    }

    var body: some View {
        switch block {
        case .unordered(let items):
            groupBlock(type: .unordered) {
                ForEach(0..<items.count, id: \.self) { idx in
                    MarkdownListItemView(item: items[idx], depth: depth, index: nil)
                }
            }
        case .ordered(let items):
            groupBlock(type: .ordered) {
                ForEach(0..<items.count, id: \.self) { idx in
                    let itemIndex = items[idx].index ?? (idx + 1)
                    MarkdownListItemView(item: items[idx], depth: depth, index: itemIndex)
                }
            }
        }
    }

    @ViewBuilder
    func groupBlock<Content: View>(type: MarkdownListBlockType, @ViewBuilder content: () -> Content) -> some View {
        let config = MarkdownBlockConfiguration(
            content: AnyView(content()),
            type: .listBlock(type),
        )
        blockStyle.render(config, fallback: .defaultStyle)
    }
}

// MARK: - Single Item

/// Passes text + metadata to blockStyle.render so decoration (marker) is overridable.
private struct MarkdownListItemView: View {
    let item: MarkdownListItem
    let depth: Int
    let index: Int?
    @Environment(\.markdownBlockStyle) private var blockStyle

    var body: some View {
        let childrenView: AnyView? = item.children.map { children in
            AnyView(MarkdownListBlockView(block: children, depth: depth + 1))
        }
        let config = MarkdownBlockConfiguration(
            content: AnyView(MarkdownTextView(text: item.text)),
            type: .listItem(depth: depth, index: index),
            children: childrenView
        )
        blockStyle.render(config, fallback: .defaultStyle)
    }
}
