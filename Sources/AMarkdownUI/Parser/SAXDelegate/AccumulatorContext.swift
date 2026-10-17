//
//  AccumulatorContext.swift
//  MarkdownUI
//
import Foundation
import SwiftUI

// List frame — one entry per open list level.
struct AccumulatorListFrame {
    enum FrameType { case unordered, ordered }
    var type: FrameType
    var items: [MarkdownListItem]
    var currentItemText: AttributedString
    var currentItemIndex: Int?
    var pendingChildren: MarkdownListBlock?

    init(type: FrameType) {
        self.type = type; items = []
        currentItemText = AttributedString(); currentItemIndex = nil; pendingChildren = nil
    }
}

// All mutable state shared across accumulator handlers for one parse run.
struct AccumulatorContext {
    var blockStack: [[ParsedBlockType]] = [[]]
    var currentBlockText = AttributedString()
    var traitStack: [MarkdownTag] = []
    var listFrameStack: [AccumulatorListFrame] = []
    var isInsideCodeBlock = false
    var codeBlockBuffer = ""
    var accumulatedTableHeaders: [AttributedString] = []
    var accumulatedTableRows: [[AttributedString]] = []
    var currentTableRowCells: [AttributedString] = []
    var processingHeaderRow = false
    var footnoteNumbering: [String: Int] = [:]
    var footnoteCounter = 0

    var columnAlignments: [TextAlignment] = []
    var parsedVariables: [String: MarkdownVariable] = [:]

    var topBlocks: [ParsedBlockType] { blockStack[0] }

    mutating func pushBlock(_ block: ParsedBlockType) {
        blockStack[blockStack.count - 1].append(block)
    }

    mutating func beginTextScope() {
        currentBlockText = AttributedString()
        traitStack.removeAll()
    }

    mutating func processCharacters(_ text: String) {
        if isInsideCodeBlock { codeBlockBuffer += text; return }
        var segment = AttributedString(text)
        var container = AttributeContainer()
        for activeTrait in traitStack {
            switch activeTrait {
            case .bold:
                var intent = container.inlinePresentationIntent ?? InlinePresentationIntent()
                intent.insert(.stronglyEmphasized)
                container.inlinePresentationIntent = intent
            case .italic:
                var intent = container.inlinePresentationIntent ?? InlinePresentationIntent()
                intent.insert(.emphasized)
                container.inlinePresentationIntent = intent
            case .inlineCode:
                container.font = .system(.callout, design: .monospaced)
                container.markdownColor = .codeText
                container.markdownBackgroundColor = .codeBackground
            case .footnoteRef(let id):
                segment = AttributedString("[\(id)]")
                if let url = URL(string: "markdown://footnote?id=\(id)") { container.link = url }
            case .link(let url):
                if let parsedURL = URL(string: url) { container.link = parsedURL }
            case .customStyle(let style, let color):
                if let s = style { container.markdownFont = s }
                if let c = color { container.markdownColor = c }
            case .strikethrough:
                container.strikethroughStyle = Text.LineStyle(pattern: .solid, color: nil)
            case .underline:
                container.underlineStyle = Text.LineStyle(pattern: .solid, color: nil)
            case .superscript:
                container.font = .caption2
                container.baselineOffset = 6
            case .subscript:
                container.font = .caption2
                container.baselineOffset = -3
            case .interpolation(let key, let fallback, let format, let font, let color):
                // Replace placeholder text with the key; resolved to actual value at render time.
                segment = AttributedString(key)
                container.markdownInterpolation = MarkdownInterpolation(key: key, fallback: fallback, format: format, font: font, color: color)
            default: break
            }
        }
        segment.mergeAttributes(container)
        if !listFrameStack.isEmpty {
            listFrameStack[listFrameStack.count - 1].currentItemText.append(segment)
        } else {
            currentBlockText.append(segment)
        }
    }

    mutating func footnoteNumber(for id: String) -> Int {
        if let n = footnoteNumbering[id] { return n }
        footnoteCounter += 1
        footnoteNumbering[id] = footnoteCounter
        return footnoteCounter
    }
}
