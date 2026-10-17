//
//  MarkdownStyle.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//

import SwiftUI

// MARK: - Paragraph Optimal Line Measure (65–75 CPL) & Input Adaptive Measure

private struct MarkdownMaxParagraphWidthKey: EnvironmentKey {
    #if os(macOS)
    static let defaultValue: CGFloat? = 840
    #else
    static let defaultValue: CGFloat? = 720
    #endif
}

private struct MarkdownMaxInputWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat? = 540
}

private struct MarkdownMaxCardWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

private struct MarkdownMinContentWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    /// The maximum readable line width for paragraphs (defaults to 720pt for 65–75 characters per line).
    /// Pass `nil` or `.infinity` to allow unconstrained full-width paragraphs.
    public var markdownMaxParagraphWidth: CGFloat? {
        get { self[MarkdownMaxParagraphWidthKey.self] }
        set { self[MarkdownMaxParagraphWidthKey.self] = newValue }
    }

    /// Backward-compatible alias for `markdownMaxParagraphWidth`.
    public var markdownMaxContentWidth: CGFloat? {
        get { self.markdownMaxParagraphWidth }
        set { self.markdownMaxParagraphWidth = newValue }
    }

    /// The maximum width for form input controls (defaults to 540pt matching Apple modal form sheet width).
    /// Pass `nil` or `.infinity` to allow unconstrained full-width inputs.
    public var markdownMaxInputWidth: CGFloat? {
        get { self[MarkdownMaxInputWidthKey.self] }
        set { self[MarkdownMaxInputWidthKey.self] = newValue }
    }

    /// The optional maximum width ceiling for card containers (defaults to `nil`, allowing content to dictate).
    public var markdownMaxCardWidth: CGFloat? {
        get { self[MarkdownMaxCardWidthKey.self] }
        set { self[MarkdownMaxCardWidthKey.self] = newValue }
    }

    /// An explicit floor on the resolved container width (defaults to `nil`, no floor).
    /// Useful when a container's width-driving children (e.g. a couple of small buttons)
    /// would otherwise resolve a width too narrow for a `markdownIgnoreInContainerSizing`
    /// sibling (e.g. a table) to render without wrapping. Tables/dividers/etc. are still
    /// excluded from the *maximum*-width calculation — this only raises the floor.
    public var markdownMinContentWidth: CGFloat? {
        get { self[MarkdownMinContentWidthKey.self] }
        set { self[MarkdownMinContentWidthKey.self] = newValue }
    }
}

extension View {
    /// Clamps the maximum paragraph width to 65–75 characters per line (defaults to 720pt).
    /// Pass `.infinity` or `nil` to disable clamping.
    public func markdownMaxParagraphWidth(_ width: CGFloat?) -> some View {
        self.environment(\.markdownMaxParagraphWidth, width)
    }

    /// Backward-compatible alias for `markdownMaxParagraphWidth(_:)`.
    public func markdownMaxContentWidth(_ width: CGFloat?) -> some View {
        self.markdownMaxParagraphWidth(width)
    }

    /// Clamps the maximum width of form input controls in vertical layouts (defaults to 540pt).
    /// Pass `.infinity` or `nil` to allow inputs to fill the container width.
    public func markdownMaxInputWidth(_ width: CGFloat?) -> some View {
        self.environment(\.markdownMaxInputWidth, width)
    }

    /// Sets an explicit maximum width ceiling for card containers.
    /// Pass `nil` to let child content determine the adaptive width.
    public func markdownMaxCardWidth(_ width: CGFloat?) -> some View {
        self.environment(\.markdownMaxCardWidth, width)
    }

    /// Sets an explicit minimum width floor for adaptive vertical containers in this hierarchy.
    /// Pass `nil` to disable (the default) and let content-driving children determine the width.
    public func markdownMinContentWidth(_ width: CGFloat?) -> some View {
        self.environment(\.markdownMinContentWidth, width)
    }
}

// MARK: - Opt-In Lazy Root Content

private struct MarkdownLazyContentKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    /// Whether the document's top-level blocks are laid out lazily (`LazyVStack`) instead of the
    /// default eager `AdaptiveVStack`. Off-screen blocks then skip measurement/layout entirely
    /// until scrolled near, which matters for very large documents.
    ///
    /// Only enable this when the `MarkdownView` is known to be embedded inside a `ScrollView` —
    /// `LazyVStack` has no concept of "visible" without a real scrolling ancestor, and will fail to
    /// render (reporting a zero/invalid size) for documents rendered directly into a fixed frame,
    /// an `ImageRenderer` snapshot, or other non-scrolled contexts (panels, accordions, conditionals
    /// nested inside a card, etc). Defaults to `false`, matching every embedding prior to this option.
    public var markdownLazyContent: Bool {
        get { self[MarkdownLazyContentKey.self] }
        set { self[MarkdownLazyContentKey.self] = newValue }
    }
}

extension View {
    /// Opts this document into lazy top-level block layout. See `markdownLazyContent` for when
    /// this is (and isn't) safe to enable.
    public func markdownLazyContent(_ enabled: Bool = true) -> some View {
        self.environment(\.markdownLazyContent, enabled)
    }
}

/// Renders the document's top-level blocks, choosing between the default eager `AdaptiveVStack`
/// and an opt-in `LazyVStack` based on `markdownLazyContent`.
private struct MarkdownRootContentStack<Content: View>: View {
    @Environment(\.markdownLazyContent) private var isLazy
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if isLazy {
            LazyVStack(alignment: .leading, spacing: 12) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            AdaptiveVStack(alignment: .leading, spacing: 12, minContainerWidth: 720) {
                content
            }
        }
    }
}

struct MarkdownContentContainer<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        MarkdownRootContainer {
            MarkdownRootContentStack {
                content
            }
            .environment(\.markdownContentSpacing, 12)
            .environment(\.markdownLayoutContext, .vertical)
        }
    }
}

extension MarkdownBlockStyle {
    static let defaultStyle = MarkdownBlockStyle { configuration in
        switch configuration.type {
        case .content:
            return AnyView(
                MarkdownRootContainer {
                    MarkdownRootContentStack {
                        configuration.content
                    }
                    .environment(\.markdownContentSpacing, 12)
                    .environment(\.markdownLayoutContext, .vertical)
                }
                .environment(\.markdownContentSpacing, 12)
                .environment(\.markdownLayoutContext, .vertical)
            )
        case .header(let level):
            return AnyView(
                configuration.content
                    .markdownHeader(level)
            )
        case .paragraph:
            return AnyView(configuration.content.markdownParagraph())

        case .unorderedList, .orderedList:
            return AnyView(configuration.content.markdownPadding(.leading, 16))

        case .listItem(let depth, let index):
            return AnyView(
                configuration.content
                    .markdownListItem(depth: depth, index: index, children: configuration.children)
            )

        case .listBlock(let type):
            return AnyView(
                configuration.content
                    .markdownListBlock(type: type)
            )
        case .table:
            return AnyView(
                configuration.content
                    .markdownTable()
            )

        case .tableCell(let isHeader, let row, let column, let totalRows, let totalColumns, let alignment):
            return AnyView(
                configuration.content
                    .markdownTableCell(isHeader: isHeader, row: row, column: column, totalRows: totalRows, totalColumns: totalColumns, alignment: alignment)
            )
        case .tableRow(let isHeader, let row):
            return AnyView(
                configuration.content
                    .markdownTableRow(isHeader: isHeader, row: row)
            )
        case .codeBlock(let language):
            return AnyView(
                configuration.content
                    .markdownCodeBlock(language: language)
            )

        case .panel(let type):
            switch type.displayMode {
            case .sheet:
                return AnyView(configuration.content.markdownSheet(type.title))
            case .page:
                return AnyView(configuration.content.markdownPage(type.title))
            case .alert, .actionSheet:
                // Unreachable in practice: alert/actionSheet panels are routed through
                // MarkdownView's native .alert()/.confirmationDialog() modifiers or
                // RichAlertOverlay.
                return AnyView(configuration.content)
            }

        case .group(let type):
            if type.style == .spacer {
                return AnyView(Spacer(minLength: 0))
            }
            return AnyView(
                configuration.content
                    .markdownGroupStyle(type)
            )
        case .button(let style, let full):
            return AnyView(
                configuration.content
                    .markdownButton(style: style, full: full)
            )
        case .selections(let style, let full):
            return AnyView(
                configuration.content
                    .markdownSelections(style: style, full: full)
            )
        case .singleSelection(let style, let full):
            return AnyView(
                configuration.content
                    .markdownSingleSelectionStyle(style: style, full: full)
            )

        case .divider:
            return AnyView(MarkdownDividerView())

        case .dividerFull:
            return AnyView(MarkdownDividerFullView())

        case .blockquote:
            return AnyView(configuration.content.markdownBlockquote())

        case .footnote(let title):
            return AnyView(
                configuration.content
                    .markdownFootnote(title: title)
            )
        case .image(let alt, _, let attributes):
            return AnyView(
                configuration.content
                    .markdownImage(alt: alt, attributes: attributes)
            )
        case .media(let media):
            return AnyView(
                configuration.content
                    .markdownMedia(media: media)
            )
        case .accordion(let style):
            return AnyView(
                configuration.content
                    .markdownAccordion(style: style){
                        configuration.children
                    }
            )
        case .inputField(_, let full):
            return AnyView(
                configuration.content
                    .markdownTextFieldStyle(full: full) {
                        configuration.children
                    }
            )
        case .inputArea(let placeHolder, let full, _):
            return AnyView(
                configuration.content
                    .markdownTextAreaStyle(
                        placeholder: placeHolder,
                        full: full,
                    ) {
                        configuration.children
                    }
            )
        case .toggle(let style, let full):
            return AnyView(
                configuration.content
                    .markdownToggleStyle(full: full, style: style) {
                        configuration.children
                    }
                )
        case .slider(_, let full, let config):
            return AnyView(
                configuration.content
                    .markdownSliderStyle(config: config, full: full) {
                        configuration.children
                    }
            )
        case .datePicker(_, let config, let full):
            return AnyView(
                configuration.content
                    .markdownDatePickerStyle(config: config, full: full) {
                        configuration.children
                    }
            )
        case .segmented(let style, let full, let config):
            return AnyView(
                configuration.content
                    .markdownSegmentedStyle(config: config, full: full, style: style) {
                        configuration.children
                    }
            )
        case .progress(let style, let full, let config):
            return AnyView(
                configuration.content
                    .markdownProgressStyle(config: config, full: full, style: style) {
                        configuration.children
                    }
            )
        case .searchablePicker(let style, let full, let config):
            return AnyView(
                configuration.content
                    .markdownSearchablePickerStyle(config: config, full: full, style: style) {
                        configuration.children
                    }
            )
        case .chart(let data):
            return AnyView(
                configuration.content
                    .markdownChart(data: data)
            )
        }
    }

    @ViewBuilder
    static func groupLayout<Content: View>(layout: MarkdownGroup.Layout, content: () -> Content) -> some View {
        switch layout {
        case .row:
            HStack {
                content()
            }
        default:
            AdaptiveVStack(alignment: .leading, spacing: 8) {
                content()
            }
        }
    }
}

// MARK: - Divider

// Reads the enclosing group's resolved spacing so the negative padding exactly
// counteracts one spacing unit on each side, leaving no extra visual gap.
// Clamped to maxParagraphWidth so standard dividers match reading measure without blowing out the container.
private struct MarkdownDividerView: View {
    @Environment(\.markdownContentSpacing) private var spacing
    @Environment(\.markdownMaxParagraphWidth) private var maxParagraphWidth
    @Environment(\.markdownIsInsideTableView) private var isInsideTableView
    @Environment(\.markdownTableViewHasIcons) private var hasIcons
    var body: some View {
        if isInsideTableView {
            Divider()
                .padding(.leading, hasIcons ? 56 : 16)
                .markdownIgnoreInContainerSizing(true)
        } else {
            Divider()
                .frame(maxWidth: maxParagraphWidth)
                .padding(.vertical, -(spacing / 2))
                .markdownIgnoreInContainerSizing(true)
        }
    }
}

// Full-bleed variant: thicker line that escapes the container's horizontal inset.
private struct MarkdownDividerFullView: View {
    @Environment(\.markdownContentSpacing) private var spacing
    @Environment(\.markdownParentBlockType) private var parentBlockType
    var body: some View {
        let isInsideContainer: Bool = {
            guard let parent = parentBlockType else { return false }
            if case .content = parent { return false }
            return true
        }()
        Rectangle()
            .fill(Color.secondary.opacity(0.25))
            .frame(height: 1)
            .padding(.vertical, -(spacing / 2))
            .markdownBleed(isInsideContainer)
            .markdownBleedLayout(isInsideContainer)
            .markdownIgnoreInContainerSizing(true)
    }
}
