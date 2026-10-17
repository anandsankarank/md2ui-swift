//
//  ParagraphHandler.swift
//  MarkdownUI
//

// MARK: - Paragraph Handler (catch-all, always returns true)
//
// Stateful to support paragraph accumulation and soft line breaks:
//   - Consecutive non-blank paragraph lines are accumulated into one paragraph block,
//     joined with a single space (standard Markdown behaviour).
//   - Trailing backslash (\) or two trailing spaces (  ) signal a hard break:
//     the join character between that line and the next is \n instead of a space.
//   - A blank line (EmptyLineHandler) calls closeImplicitBlocks() → close() → flush.
//   - Any structural element (list, header, …) also calls closeImplicitBlocks() first.
//   - Implements MarkdownImplicitCloseHandler so all of the above flush automatically.
final class ParagraphHandler: MarkdownLineHandler,
                               MarkdownImplicitCloseHandler,
                               MarkdownResettableHandler,
                               MarkdownFinalizableHandler {
    unowned let parser: any MarkdownParserContext

    private struct PendingLine {
        let text: String
        let hasSoftBreak: Bool
    }
    private var pending: [PendingLine] = []

    init(parser: any MarkdownParserContext) {
        self.parser = parser
    }

    func handle(line: String, trimmed: String) -> Bool {
        // Close every other implicit block (list, table) but not ourselves —
        // a continuation line must not flush the pending buffer before we append to it.
        parser.closeImplicitBlocks(excluding: self)

        let leadingStripped = String(line.drop(while: { $0 == " " || $0 == "\t" }))
        let (content, hasSoftBreak) = detectSoftBreak(leadingStripped)
        pending.append(PendingLine(text: content, hasSoftBreak: hasSoftBreak))
        // Always accumulate — only flush when a blank line or structural break arrives.
        return true
    }

    // MARK: - Protocol conformances

    func close() { flush() }
    func reset() { pending.removeAll() }
    func finalize() { flush() }

    // MARK: - Helpers

    private func flush() {
        guard !pending.isEmpty else { return }
        parser.emitStart(.paragraph)
        for (i, entry) in pending.enumerated() {
            parser.parseInlineContent(entry.text)
            guard i < pending.count - 1 else { continue }
            // Hard break after a soft-break line; soft space join otherwise.
            parser.emitCharacters(entry.hasSoftBreak ? "\n" : " ")
        }
        parser.emitEnd(.paragraph)
        pending.removeAll()
    }

    // Strips the soft-break marker and returns (content, hasSoftBreak).
    // Trailing two-or-more spaces  →  soft break (strip all trailing spaces).
    // Trailing odd count of backslashes  →  soft break (strip one backslash).
    // Even count of trailing backslashes  →  escaped backslash(es), no soft break.
    private func detectSoftBreak(_ line: String) -> (String, Bool) {
        if line.hasSuffix("  ") {
            var content = line
            while content.last == " " { content.removeLast() }
            return (content, true)
        }
        if line.hasSuffix("\\") {
            var count = 0
            for ch in line.reversed() {
                guard ch == "\\" else { break }
                count += 1
            }
            if count % 2 == 1 {
                return (String(line.dropLast()), true)
            }
        }
        return (line, false)
    }
}
