//
//  EmptyLineHandler.swift
//  MarkdownUI
//

// MARK: - Empty Line Handler
struct EmptyLineHandler: MarkdownLineHandler {
    unowned let parser: any MarkdownParserContext
    func handle(line: String, trimmed: String) -> Bool {
        guard trimmed.isEmpty else { return false }
        parser.closeImplicitBlocks(); return true
    }
}
