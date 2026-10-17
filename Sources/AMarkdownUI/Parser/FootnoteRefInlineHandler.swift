//
//  FootnoteRefInlineHandler.swift
//  MarkdownUI
//

// MARK: - Footnote Reference Handler ([^id])
// Must appear before LinkInlineHandler so [^ is tested before [.
struct FootnoteRefInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        guard text[index...].hasPrefix("[^") else { return nil }
        let afterCaret = text.index(index, offsetBy: 2)
        guard afterCaret < text.endIndex,
              let bracketClose = text[afterCaret...].firstIndex(of: "]") else { return nil }
        let id = String(text[afterCaret..<bracketClose])
        guard !id.isEmpty else { return nil }
        context.flush()
        context.parser.emitStart(.footnoteRef(id: id))
        context.parser.emitCharacters(id)
        context.parser.emitEnd(.footnoteRef(id: id))
        return text.index(after: bracketClose)
    }
}
