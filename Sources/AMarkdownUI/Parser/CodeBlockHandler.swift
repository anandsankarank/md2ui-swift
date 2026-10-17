//
//  CodeBlockHandler.swift
//  MarkdownUI
//

// MARK: - Code Block Handler (```)
// Owns: isInsideCodeBlock, codeBlockLanguage.
final class CodeBlockHandler: MarkdownLineHandler, MarkdownFinalizableHandler, MarkdownResettableHandler {
    unowned let parser: any MarkdownParserContext
    private var isInsideCodeBlock = false
    private var codeBlockLanguage: String? = nil

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() { isInsideCodeBlock = false; codeBlockLanguage = nil }

    func finalize() {
        if isInsideCodeBlock {
            parser.emitEnd(.codeBlock(language: codeBlockLanguage))
        }
    }

    func handle(line: String, trimmed: String) -> Bool {
        if isInsideCodeBlock {
            if trimmed == "```" {
                parser.emitEnd(.codeBlock(language: codeBlockLanguage))
                isInsideCodeBlock = false; codeBlockLanguage = nil
            } else {
                parser.emitCharacters(line + "\n")
            }
            return true
        }
        guard trimmed.hasPrefix("```") else { return false }
        parser.closeImplicitBlocks()
        let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        codeBlockLanguage = lang.isEmpty ? nil : lang
        parser.emitStart(.codeBlock(language: codeBlockLanguage))
        isInsideCodeBlock = true
        return true
    }
}
