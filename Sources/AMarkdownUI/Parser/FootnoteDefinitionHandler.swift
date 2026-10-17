//
//  FootnoteDefinitionHandler.swift
//  MarkdownUI
//

// MARK: - Footnote Definition Handler ([^id]: text)
struct FootnoteDefinitionHandler: MarkdownLineHandler {
    unowned let parser: any MarkdownParserContext
    func handle(line: String, trimmed: String) -> Bool {
        guard trimmed.hasPrefix("[^"), let bracketClose = trimmed.firstIndex(of: "]") else { return false }
        let id = String(trimmed[trimmed.index(trimmed.startIndex, offsetBy: 2)..<bracketClose])
        let afterBracket = trimmed.index(after: bracketClose)
        guard !id.isEmpty, afterBracket < trimmed.endIndex, trimmed[afterBracket] == ":" else { return false }
        let defText = String(trimmed[trimmed.index(after: afterBracket)...]).trimmingCharacters(in: .whitespaces)
        parser.closeImplicitBlocks()
        parser.emitStart(.footnoteDefinition(id: id))
        parser.parseInlineContent(defText)
        parser.emitEnd(.footnoteDefinition(id: id))
        return true
    }
}
