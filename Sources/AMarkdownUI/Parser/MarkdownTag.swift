//
//  MarkdownTag.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//

import Foundation
@preconcurrency import SwiftUI

enum MarkdownTag: Hashable, Sendable {
    case header(level: Int)
    case metric(level: Int, delta: MarkdownMetricDelta)
    case paragraph
    case bold
    case italic
    case inlineCode
    case customStyle(font: MarkdownFontPalette.MarkdownFont?, color: MarkdownColorPalette.MarkdownColor?)
    case link(url: String)
    case group(type: MarkdownGroup)

    // MARK: - List & Table Streaming Scope Tags
    case unorderedList
    case orderedList
    case listItem(index: Int?) // nil indicates unordered
    case table
    case tableAlignments([TextAlignment])
    case tableRow(isHeader: Bool)
    case tableCell

    // MARK: - Code Block
    case codeBlock(language: String?)

    // MARK: - Footnotes
    case footnoteRef(id: String)
    case footnoteDefinition(id: String)

    // MARK: - Panel Definition
    case panel(type: MarkdownPanel, rawMarkdown: String)

    // MARK: - Action
    case action(type: MarkdownAction)

    // MARK: - Input (??? fence)
    case input(type: MarkdownInput)

    // MARK: - Data Variable (@key(value) line)
    case variable(key: String, value: MarkdownVariable)

    // MARK: - Divider
    case divider
    case dividerFull

    // MARK: - Blockquote
    case blockquote(rawMarkdown: String)

    // MARK: - Strikethrough / Underline / Superscript / Subscript
    case strikethrough
    case underline
    case superscript
    case `subscript`

    // MARK: - Accordion (^^^ fence)
    case accordion(id: String)
    case accordionItemDefault(id: String, initiallyOpen: Bool, style: MarkdownAccordion.Style)
    case accordionItemExpanded(id: String)

    // MARK: - Conditional (||| fence)
    case conditional(id: String, exprString: String, announcement: String? = nil)
    case conditionalTrue(id: String)
    case conditionalFalse(id: String)
    case conditionalCase(value: String, transitionDelay: Double?, transitionTarget: String?, announcement: String? = nil)
    case conditionalDefault(id: String)

    // MARK: - Image & Media
    case image(alt: String, url: String, attributes: MarkdownImageAttributes)
    case media(MarkdownMedia)

    // MARK: - Inline Variable Interpolation ({{key}} / {{key|fallback|format:.style,color}})
    case interpolation(
        key: String,
        fallback: String?,
        format: String?,
        font: MarkdownFontPalette.MarkdownFont?,
        color: MarkdownColorPalette.MarkdownColor?
    )
}

// MARK: - Recursive List Model

struct MarkdownListItem: Sendable {
    var text: AttributedString
    var index: Int?               // nil for unordered items
    var children: MarkdownListBlock?

    init(text: AttributedString = AttributedString(), index: Int? = nil, children: MarkdownListBlock? = nil) {
        self.text = text
        self.index = index
        self.children = children
    }
}

indirect enum MarkdownListBlock: Sendable {
    case unordered(items: [MarkdownListItem])
    case ordered(items: [MarkdownListItem])
}

// MARK: - Element & Block Types


indirect enum ParsedBlockType: Sendable {
    case header(level: Int, text: AttributedString)
    case metric(level: Int, text: AttributedString, delta: MarkdownMetricDelta)
    case paragraph(text: AttributedString)
    case unorderedList(MarkdownListBlock)
    case orderedList(MarkdownListBlock)
    case table(headers: [AttributedString], rows: [[AttributedString]], alignments: [TextAlignment])
    case codeBlock(language: String?, code: String)
    case group(type: MarkdownGroup, blocks: [ParsedBlockType])
    case footnoteDefinition(id: String, number: Int, text: AttributedString)
    case panel(type: MarkdownPanel, rawMarkdown: String)
    case action(type: MarkdownAction, blocks: [ParsedBlockType])
    case input(type: MarkdownInput, blocks: [ParsedBlockType])
    case divider
    case dividerFull
    case blockquote(rawMarkdown: String, blocks: [ParsedBlockType])
    case image(alt: String, url: String, attributes: MarkdownImageAttributes)
    case media(MarkdownMedia)
    case accordion(id: String, item: MarkdownAccordion)
    case conditional(item: MarkdownConditional)
}
