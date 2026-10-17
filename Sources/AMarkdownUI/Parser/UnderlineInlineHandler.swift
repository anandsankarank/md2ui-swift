//
//  UnderlineInlineHandler.swift
//  MarkdownUI
//

// MARK: - Underline Handler (++text++)
struct UnderlineInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        let remainder = text[index...]
        guard remainder.hasPrefix("++") else { return nil }
        context.flush()
        if context.openTokens.contains("++") {
            context.openTokens.removeAll { $0 == "++" }
            context.parser.emitEnd(.underline)
        } else {
            context.openTokens.append("++")
            context.parser.emitStart(.underline)
        }
        return text.index(index, offsetBy: 2)
    }
}
