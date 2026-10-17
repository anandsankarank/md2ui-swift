//
//  CodeBlockAccumulatorHandler.swift
//  MarkdownUI
//

// Handles code block elements. Raw lines land in codeBlockBuffer via processCharacters.
struct CodeBlockAccumulatorHandler: MarkdownAccumulatorHandler {
    func canHandle(_ tag: MarkdownTag) -> Bool {
        if case .codeBlock = tag { return true }; return false
    }

    func didStart(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        context.isInsideCodeBlock = true
        context.codeBlockBuffer = ""
        context.traitStack.removeAll()
    }

    func didEnd(_ tag: MarkdownTag, context: inout AccumulatorContext) {
        guard case .codeBlock(let language) = tag else { return }
        let code = context.codeBlockBuffer.trimmingCharacters(in: .newlines)
        context.pushBlock(.codeBlock(language: language, code: code))
        context.isInsideCodeBlock = false
        context.codeBlockBuffer = ""
    }
}
