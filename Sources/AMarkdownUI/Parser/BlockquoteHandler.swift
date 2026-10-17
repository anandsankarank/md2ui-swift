//
//  BlockquoteHandler.swift
//  MarkdownUI
//

// MARK: - Blockquote Line Handler (> lines)
// Collects consecutive `> …` lines, then emits a single .blockquote(rawMarkdown:) start+end pair.
final class BlockquoteHandler: MarkdownLineHandler, MarkdownImplicitCloseHandler, MarkdownResettableHandler {
    unowned let parser: any MarkdownParserContext
    private var lines: [String] = []

    init(parser: any MarkdownParserContext) { self.parser = parser }

    func reset() { lines.removeAll() }

    func handle(line: String, trimmed: String) -> Bool {
        // `>` opens a blockquote; `>>>` is the panel fence — never consume it here.
        guard trimmed.hasPrefix(">"), !trimmed.hasPrefix(">>>") else {
            if !lines.isEmpty { flush() }
            return false
        }
        if lines.isEmpty { parser.closeImplicitBlocks(excluding: self) }
        lines.append(trimmed)
        return true
    }

    func close() {
        guard !lines.isEmpty else { return }
        flush()
    }

    private func flush() {
        let stripped: [String] = lines.map { line in
            if line.hasPrefix("> ") { return String(line.dropFirst(2)) }
            if line.hasPrefix(">")  { return String(line.dropFirst(1)) }
            return line
        }
        let raw = stripped.joined(separator: "\n")
        parser.emitStart(.blockquote(rawMarkdown: raw))
        parser.emitEnd(.blockquote(rawMarkdown: raw))
        lines.removeAll()
    }
}
