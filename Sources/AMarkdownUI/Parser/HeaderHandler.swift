//
//  HeaderHandler.swift
//  MarkdownUI
//

// MARK: - Header Handler (# Heading)
struct HeaderHandler: MarkdownLineHandler {
    unowned let parser: any MarkdownParserContext
    func handle(line: String, trimmed: String) -> Bool {
        guard trimmed.hasPrefix("#") else { return false }
        let words = trimmed.components(separatedBy: .whitespaces)
        let level = words.first?.count ?? 1
        let contentText = words.dropFirst().joined(separator: " ")
        parser.closeImplicitBlocks()
        if let (cleanedText, delta) = MarkdownMetricDelta.parse(from: contentText) {
            parser.emitStart(.metric(level: level, delta: delta))
            parser.parseInlineContent(cleanedText)
            parser.emitEnd(.metric(level: level, delta: delta))
        } else {
            parser.emitStart(.header(level: level))
            parser.parseInlineContent(contentText)
            parser.emitEnd(.header(level: level))
        }
        return true
    }
}
