//
//  AutolinkInlineHandler.swift
//  MarkdownUI
//

// MARK: - Autolink Handler (<https://...> and <email@domain>)
// Detects CommonMark autolinks: angle-bracket-wrapped URLs and email addresses.
// Reuses the existing .link(url:) tag so no new accumulator handler is needed.
struct AutolinkInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        guard text[index] == "<" else { return nil }
        let afterOpen = text.index(after: index)
        guard afterOpen < text.endIndex else { return nil }
        guard let closeRange = text.range(of: ">", range: afterOpen..<text.endIndex) else { return nil }
        let content = String(text[afterOpen..<closeRange.lowerBound])
        // Accept URL autolinks (http/https/ftp) or email autolinks (contains @, no spaces)
        let isURL = content.lowercased().hasPrefix("http://") || content.lowercased().hasPrefix("https://") || content.lowercased().hasPrefix("ftp://")
        let isEmail = !content.contains(" ") && content.contains("@") && !content.hasPrefix("@")
        guard isURL || isEmail else { return nil }
        let urlString = isEmail ? "mailto:\(content)" : content
        context.flush()
        context.parser.emitStart(.link(url: urlString))
        context.parser.emitCharacters(content)
        context.parser.emitEnd(.link(url: urlString))
        return closeRange.upperBound
    }
}
