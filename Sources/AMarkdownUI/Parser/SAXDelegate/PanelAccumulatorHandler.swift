//
//  PanelAccumulatorHandler.swift
//  MarkdownUI
//

// Handles panel blocks. Panel body is stored as raw markdown — no block scope needed.
struct PanelAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .panel = tag { return true }; return false
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {}

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .panel(let type, let rawMarkdown) = tag else { return }
        context.pushBlock(.panel(type: type, rawMarkdown: rawMarkdown))
    }
}
