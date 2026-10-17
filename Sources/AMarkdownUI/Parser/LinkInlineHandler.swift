//
//  LinkInlineHandler.swift
//  MarkdownUI
//

// MARK: - Link Handler ([text](url))
struct LinkInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        guard text[index...].hasPrefix("["),
              let bracketClose = text[index...].firstIndex(of: "]") else { return nil }
        let afterBracket = text.index(after: bracketClose)
        guard afterBracket < text.endIndex, text[afterBracket] == "(" else { return nil }
        let parenStart = text.index(after: afterBracket)
        var depth = 1
        var scan = parenStart
        var parenClose: String.Index? = nil
        while scan < text.endIndex {
            if text[scan] == "(" {
                depth += 1
            } else if text[scan] == ")" {
                depth -= 1
                if depth == 0 {
                    parenClose = scan
                    break
                }
            }
            scan = text.index(after: scan)
        }
        guard let parenClose else { return nil }
        var endIndex = text.index(after: parenClose)
        // Check for optional trailing attributes like {style:primary}
        var probe = endIndex
        while probe < text.endIndex && text[probe] == " " {
            probe = text.index(after: probe)
        }
        var customTag: MarkdownTag? = nil
        if probe < text.endIndex && text[probe] == "{" {
            if let braceClose = text[probe...].firstIndex(of: "}") {
                let inside = String(text[text.index(after: probe)..<braceClose]).trimmingCharacters(in: .whitespaces)
                let lower = inside.lowercased()
                if lower.contains("primary") {
                    customTag = .customStyle(font: .headline, color: nil)
                } else if lower.contains("destructive") {
                    customTag = .customStyle(font: .headline, color: .red)
                } else if lower.contains("ghost") {
                    customTag = .customStyle(font: nil, color: .secondary)
                }
                endIndex = text.index(after: braceClose)
            }
        }

        context.flush()
        let linkText = String(text[text.index(after: index)..<bracketClose])
        let url = String(text[parenStart..<parenClose])
        if let customTag {
            context.parser.emitStart(customTag)
        }
        context.parser.emitStart(.link(url: url))
        context.parser.parseInlineContent(linkText)
        context.parser.emitEnd(.link(url: url))
        if let customTag {
            context.parser.emitEnd(customTag)
        }
        return endIndex
    }
}
