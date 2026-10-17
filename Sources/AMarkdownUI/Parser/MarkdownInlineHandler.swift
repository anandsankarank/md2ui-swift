//
//  MarkdownInlineHandler.swift
//  MarkdownUI
//

// Each inline token (bold, link, code, etc.) implements this protocol.
// The inline scan loop tries each handler in order; the first to return a non-nil
// index wins and advances the scanner past the consumed span.
protocol MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index?
}

// Mutable state for one parseInlineContent() invocation.
// Passed inout so all handlers share a single text buffer and open-token stacks.
struct InlineParseContext {
    unowned let parser: any MarkdownParserContext
    var textBuffer = ""
    var openTokens: [String] = []
    var openCustomStyles: [MarkdownTag] = []

    mutating func flush() {
        guard !textBuffer.isEmpty else { return }
        parser.emitCharacters(textBuffer)
        textBuffer = ""
    }
}
