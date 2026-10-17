//
//  MarkdownBlockStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//

import SwiftUI

@MainActor
public struct MarkdownBlockStyle {
    // The closure returns an optional View.
    // Returning nil means "I don't want to override this, use the fallback."
    public var configure: @MainActor (MarkdownBlockConfiguration) -> AnyView?

    public init(
        configure: @escaping @MainActor (MarkdownBlockConfiguration) -> AnyView?
    ) {
        self.configure = configure
    }

    // Resolves the final view. Container blocks register themselves so their children can read
    // markdownParentBlockType. Leaf blocks (paragraph, header, image, codeBlock) intentionally
    // do NOT register — they need to read the parent container's type, not their own.
    @MainActor
    public func render(_ configuration: MarkdownBlockConfiguration, fallback: MarkdownBlockStyle) -> AnyView {
        let view = self.configure(configuration) ?? fallback.configure(configuration) ?? configuration.content
        let spaced = AnyView(view.modifier(MarkdownPairwiseSpacingModifier(currentKind: configuration.type.spacingKey)))
        guard configuration.type.isMarkdownContainer else { return spaced }
        return AnyView(spaced.modifier(MarkdownParentBlockModifier(type: configuration.type)))
    }
}

// Default layout implementation
@MainActor
struct MarkdownBlockStyleKey: EnvironmentKey {
    static let defaultValue = MarkdownBlockStyle.defaultStyle
}

extension EnvironmentValues {
    @MainActor
    public var markdownBlockStyle: MarkdownBlockStyle {
        get { self[MarkdownBlockStyleKey.self] }
        set { self[MarkdownBlockStyleKey.self] = newValue }
    }
}

extension MarkdownBlockStyle {
    public typealias Target = MarkdownBlockStyleTarget
}

extension View {
    public func markdownBlockStyle(
        @ViewBuilder transform: @escaping @MainActor (MarkdownBlockConfiguration) -> AnyView?
    ) -> some View {
        self.modifier(MarkdownBlockStyleModifier(transform: transform))
    }

    /// Overrides styling for a specific block kind, optionally targeting a style archetype or custom name.
    ///
    /// When matched, your closure receives the block's configuration (with `configuration.content`,
    /// `configuration.type`, and `configuration.children`). Returning your view directly replaces
    /// the default rendering. Other block kinds and un-matched style names fall through untouched.
    ///
    /// - Parameters:
    ///   - kind: The block classification to target (e.g. `.group`, `.button`, `.inputField`).
    ///   - style: Optional style enum to target (e.g. `.custom("promoCard")`, `.card`, `.primary`, `.default`).
    ///            Also accepts string literals (e.g. `"promoCard"`). If `nil`, matches all blocks of this kind.
    ///   - transform: A closure returning the custom view to display for this block.
    public func markdownBlockStyle<V: View>(
        _ kind: MarkdownBlockKind,
        style: MarkdownBlockStyleTarget? = nil,
        @ViewBuilder transform: @escaping @MainActor (MarkdownBlockConfiguration) -> V
    ) -> some View {
        markdownBlockStyle { configuration in
            guard configuration.type.kind == kind else { return nil }
            if let targetStyle = style {
                guard let blockStyle = configuration.type.styleName,
                      blockStyle.lowercased() == targetStyle.styleName.lowercased() else {
                    return nil
                }
            }
            return AnyView(transform(configuration))
        }
    }
}

private struct MarkdownBlockStyleModifier: ViewModifier {
    @Environment(\.markdownBlockStyle) private var currentStyle
    let transform: @MainActor (MarkdownBlockConfiguration) -> AnyView?

    func body(content: Content) -> some View {
        let mergedStyle = MarkdownBlockStyle { configuration in
            // 1. Try to use the new style override
            if let customView = transform(configuration) {
                return customView
            }
            // 2. If the new style returns nil, fall back to the existing environment style
            return currentStyle.configure(configuration)
        }

        content.environment(\.markdownBlockStyle, mergedStyle)
    }
}

// MARK: - Parent block type registration

// Wraps a container block's styled view and injects its type into the environment.
// Only container blocks use this; leaf blocks read the nearest container's type instead.
struct MarkdownParentBlockModifier: ViewModifier {
    let type: MarkdownBlockType
    func body(content: Content) -> some View {
        content.environment(\.markdownParentBlockType, type)
    }
}

extension MarkdownBlockType {
    // true for blocks that contain other rendered blocks (their children need to know the parent type).
    // false for leaf blocks (paragraph, header, image, codeBlock) which only render inline content.
    var isMarkdownContainer: Bool {
        switch self {
        case .content, .unorderedList, .orderedList, .listItem, .listBlock,
             .table, .tableRow, .tableCell, .group, .panel, .footnote, .blockquote, .button:
            return true
        case .accordion:
            return true
        case .header, .paragraph, .codeBlock, .image, .media, .divider, .dividerFull, .chart:
            return false
        case .selections, .singleSelection, .inputField, .inputArea, .datePicker, .slider, .toggle, .segmented, .progress, .searchablePicker:
            return false
        }
    }
}

// MARK: - Parent block type environment

struct MarkdownParentBlockTypeKey: EnvironmentKey {
    static let defaultValue: MarkdownBlockType? = nil
}

extension EnvironmentValues {
    /// The `MarkdownBlockType` of the nearest enclosing rendered block, or `nil` at the
    /// document root. The library sets this automatically for every block it renders.
    ///
    /// Read this in a custom `markdownBlockStyle` closure or a child view to adapt rendering
    /// based on the containing block. For example:
    ///
    /// ```swift
    /// @Environment(\.markdownParentBlockType) var parentType
    ///
    /// // Adjust style when inside a hero banner
    /// if case .group(let g) = parentType, g.style == .hero { … }
    ///
    /// // Compact padding when inside a table cell
    /// if case .tableCell = parentType { … }
    /// ```
    public var markdownParentBlockType: MarkdownBlockType? {
        get { self[MarkdownParentBlockTypeKey.self] }
        set { self[MarkdownParentBlockTypeKey.self] = newValue }
    }
}
