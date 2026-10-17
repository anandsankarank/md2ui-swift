//
//  DividerHandler.swift
//  MarkdownUI
//

// MARK: - Divider Handler (---, ***, ___)
// Handles standalone thematic break lines outside of group header sections.
// `---` inside a group header is consumed by GroupHandler first.
// Dash variants (`- - -`) are intentionally excluded — `ListHandler` claims them first.
final class DividerHandler: MarkdownLineHandler {
    unowned let parser: any MarkdownParserContext
    init(parser: any MarkdownParserContext) { self.parser = parser }

    func handle(line: String, trimmed: String) -> Bool {
        if trimmed == "===" {
            parser.closeImplicitBlocks()
            parser.emitStart(.dividerFull)
            parser.emitEnd(.dividerFull)
            return true
        }
        guard isThematicBreak(trimmed) else { return false }
        parser.closeImplicitBlocks()
        parser.emitStart(.divider)
        parser.emitEnd(.divider)
        return true
    }

    // Returns true for `---`, `***`, `___` and spaced variants like `* * *`, `_ _ _`.
    // All non-space characters must be the same and there must be at least 3 of them.
    private func isThematicBreak(_ trimmed: String) -> Bool {
        guard !trimmed.isEmpty else { return false }
        let nonSpace = trimmed.filter { $0 != " " }
        guard nonSpace.count >= 3, let first = nonSpace.first else { return false }
        guard first == "-" || first == "*" || first == "_" else { return false }
        guard nonSpace.allSatisfy({ $0 == first }) else { return false }
        // Reject if any non-marker characters are present (e.g. `-- text`)
        return trimmed.allSatisfy { $0 == first || $0 == " " }
    }
}
