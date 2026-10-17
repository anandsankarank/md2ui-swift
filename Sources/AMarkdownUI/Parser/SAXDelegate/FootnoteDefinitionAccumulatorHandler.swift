//
//  FootnoteDefinitionAccumulatorHandler.swift
//  MarkdownUI
//

// Handles footnote definition blocks ([^id]: text).
struct FootnoteDefinitionAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .footnoteDefinition = tag { return true }; return false
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        context.beginTextScope()
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .footnoteDefinition(let id) = tag else { return }
        let n = context.footnoteNumber(for: id)
        context.pushBlock(.footnoteDefinition(id: id, number: n, text: context.currentBlockText))
    }
}
