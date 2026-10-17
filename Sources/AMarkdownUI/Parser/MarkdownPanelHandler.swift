//
//  MarkdownPanelHandler.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/2/26.
//
import Foundation

// Tracks a >>> panel block while it's being parsed.
// inHeader is true until the --- separator; body lines are collected as raw text.
struct MPanelFrame {
    var id: String
    var title: String?
    var displayMode: MarkdownPanel.DisplayMode
    var inHeader: Bool
    var bodyLines: [String]

    init(id: String) {
        self.id = id
        self.title = nil
        self.displayMode = .sheet
        self.inHeader = true
        self.bodyLines = []
    }
}

// MARK: - Panel Handler (>>>)
// Owns: panelStack, isInsidePanelCodeBlock.
// Leads the chain so its body-mode raw pass-through captures ``` lines
// before CodeBlockHandler can open a new code block.
final class MarkdownPanelHandler: MarkdownLineHandler, MarkdownFinalizableHandler, MarkdownResettableHandler {
    unowned let parser: any MarkdownParserContext
    private var panelStack: [MPanelFrame] = []
    private var isInsidePanelCodeBlock = false

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() { panelStack = []; isInsidePanelCodeBlock = false }

    func finalize() {
        while !panelStack.isEmpty {
            let frame = panelStack.removeLast()
            let rawMarkdown = frame.bodyLines.joined(separator: "\n").trimmingCharacters(in: .newlines)
            let panel = MarkdownPanel(
                id: frame.id,
                title: frame.title,
                displayMode: frame.displayMode
            )
            parser.emitEnd(.panel(type: panel, rawMarkdown: rawMarkdown))
        }
    }

    func handle(line: String, trimmed: String) -> Bool {
        if !panelStack.isEmpty, !panelStack[panelStack.count - 1].inHeader {
            return handleBody(line: line, trimmed: trimmed)
        }
        if trimmed.hasPrefix(">>>"), trimmed.count > 3 { return handleOpen(trimmed: trimmed) }
        if !panelStack.isEmpty, panelStack[panelStack.count - 1].inHeader {
            return handleHeader(line: line, trimmed: trimmed)
        }
        return false
    }

    private func handleBody(line: String, trimmed: String) -> Bool {
        if trimmed.hasPrefix("```") { isInsidePanelCodeBlock.toggle() }
        if !isInsidePanelCodeBlock && trimmed == ">>>" {
            let frame = panelStack.removeLast()
            let rawMarkdown = frame.bodyLines.joined(separator: "\n").trimmingCharacters(in: .newlines)
            let panel = MarkdownPanel(
                id: frame.id,
                title: frame.title,
                displayMode: frame.displayMode
            )
            parser.emitEnd(.panel(type: panel, rawMarkdown: rawMarkdown))
            isInsidePanelCodeBlock = false
        } else {
            panelStack[panelStack.count - 1].bodyLines.append(line)
        }
        return true
    }

    private func handleOpen(trimmed: String) -> Bool {
        parser.closeImplicitBlocks()
        let id = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        panelStack.append(MPanelFrame(id: id))
        return true
    }

    private func handleHeader(line: String, trimmed: String) -> Bool {
        let lower = trimmed.lowercased()
        if lower.hasPrefix("title:") {
            let value = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            panelStack[panelStack.count - 1].title = value.isEmpty ? nil : value
            return true
        }
        if lower.hasPrefix("displaymode:") {
            let value = String(trimmed.dropFirst(12)).trimmingCharacters(in: .whitespaces)
            panelStack[panelStack.count - 1].displayMode = MarkdownPanel.DisplayMode.mode(for: value)
            return true
        }
        if lower.hasPrefix("mode:") {
            let value = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            panelStack[panelStack.count - 1].displayMode = MarkdownPanel.DisplayMode.mode(for: value)
            return true
        }
        if lower.hasPrefix("display:") {
            let value = String(trimmed.dropFirst(8)).trimmingCharacters(in: .whitespaces)
            panelStack[panelStack.count - 1].displayMode = MarkdownPanel.DisplayMode.mode(for: value)
            return true
        }
        if trimmed == ">>>" {
            let frame = panelStack.removeLast()
            let panel = MarkdownPanel(
                id: frame.id,
                title: frame.title,
                displayMode: frame.displayMode
            )
            parser.emitEnd(.panel(type: panel, rawMarkdown: ""))
            return true
        }
        if trimmed == "---" { panelStack[panelStack.count - 1].inHeader = false; return true }
        // Implicit header end: transition to body and collect this line
        panelStack[panelStack.count - 1].inHeader = false
        panelStack[panelStack.count - 1].bodyLines.append(line)
        return true
    }
}
