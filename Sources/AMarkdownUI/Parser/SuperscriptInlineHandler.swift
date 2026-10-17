//
//  SuperscriptInlineHandler.swift
//  MarkdownUI
//

// MARK: - Superscript Handler (^text^)
struct SuperscriptInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        guard text[index] == "^" else { return nil }
        context.flush()
        if context.openTokens.contains("^") {
            context.openTokens.removeAll { $0 == "^" }
            context.parser.emitEnd(.superscript)
        } else {
            context.openTokens.append("^")
            context.parser.emitStart(.superscript)
        }
        return text.index(after: index)
    }
}
