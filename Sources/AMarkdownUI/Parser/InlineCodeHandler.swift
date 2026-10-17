//
//  InlineCodeHandler.swift
//  MarkdownUI
//

// MARK: - Inline Code Handler (` `, `` ` ``, etc.)
// Counts the opening backtick run and searches for a closing run of the exact same length.
// This handles the CommonMark multi-backtick escaping pattern:
//   ``use `backtick` inside``  →  code span containing a literal backtick
struct InlineCodeHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        guard text[index] == "`" else { return nil }

        // Count consecutive opening backticks
        var openEnd = index
        while openEnd < text.endIndex && text[openEnd] == "`" {
            openEnd = text.index(after: openEnd)
        }
        let openCount = text.distance(from: index, to: openEnd)

        // Scan forward for a closing run of exactly openCount backticks
        var i = openEnd
        while i < text.endIndex {
            guard text[i] == "`" else { i = text.index(after: i); continue }
            // Measure this backtick run
            var closeEnd = i
            while closeEnd < text.endIndex && text[closeEnd] == "`" {
                closeEnd = text.index(after: closeEnd)
            }
            let closeCount = text.distance(from: i, to: closeEnd)
            if closeCount == openCount {
                context.flush()
                let codeText = String(text[openEnd..<i])
                context.parser.emitStart(.inlineCode)
                context.parser.emitCharacters(codeText)
                context.parser.emitEnd(.inlineCode)
                return closeEnd
            }
            // Wrong run length — skip entire run and keep scanning
            i = closeEnd
        }
        return nil
    }
}
