//
//  SubscriptInlineHandler.swift
//  MarkdownUI
//

// MARK: - Subscript Handler (~text~)
// Placed after StrikethroughInlineHandler in the chain so ~~ is consumed first.
struct SubscriptInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        let remainder = text[index...]
        // Only match a lone ~ — ~~ has already been claimed by strikethrough.
        guard remainder.hasPrefix("~"), !remainder.hasPrefix("~~") else { return nil }
        context.flush()
        if context.openTokens.contains("~") {
            context.openTokens.removeAll { $0 == "~" }
            context.parser.emitEnd(.subscript)
        } else {
            context.openTokens.append("~")
            context.parser.emitStart(.subscript)
        }
        return text.index(after: index)
    }
}
