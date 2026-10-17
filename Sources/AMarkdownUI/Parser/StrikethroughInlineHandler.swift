//
//  StrikethroughInlineHandler.swift
//  MarkdownUI
//

// MARK: - Strikethrough Handler (~~text~~)
struct StrikethroughInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        let remainder = text[index...]
        guard remainder.hasPrefix("~~") else { return nil }
        context.flush()
        if context.openTokens.contains("~~") {
            context.openTokens.removeAll { $0 == "~~" }
            context.parser.emitEnd(.strikethrough)
        } else {
            context.openTokens.append("~~")
            context.parser.emitStart(.strikethrough)
        }
        return text.index(index, offsetBy: 2)
    }
}
