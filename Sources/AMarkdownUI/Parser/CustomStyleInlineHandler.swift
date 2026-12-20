//
//  CustomStyleInlineHandler.swift
//  MarkdownUI
//

// MARK: - Custom Style Handler ({.font,color}…{})
struct CustomStyleInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        guard text[index...].hasPrefix("{"),
              let braceClose = text[index...].firstIndex(of: "}") else { return nil }
        let tagContent = String(text[text.index(after: index)..<braceClose])
        if tagContent.isEmpty {
            context.flush()
            if let last = context.openCustomStyles.popLast() {
                context.parser.emitEnd(last)
            }
            return text.index(after: braceClose)
        } else {
            let (styleStr, colorStr) = parseStyleTag(tagContent)
            guard styleStr != nil || colorStr != nil else { return nil }
            context.flush()
            let font = styleStr.map { MarkdownFontPalette.MarkdownFont.font(for: $0.lowercased()) }
            let color = colorStr.map { MarkdownColorPalette.MarkdownColor.color(for: $0) }
            let tag = MarkdownTag.customStyle(font: font, color: color)
            context.parser.emitStart(tag)
            context.openCustomStyles.append(tag)
            return text.index(after: braceClose)
        }
    }

    /// Only named semantic/palette tokens are allowed in `.mdui` markup
    /// (disallows raw `#hex`, `rgb(...)`, `hsl(...)`, or numeric font-size literals).
    static func isSemanticStyleToken(_ value: String) -> Bool {
        guard let first = value.first, first.isASCII, first.isLetter else { return false }
        return value.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }

    private func parseStyleTag(_ content: String) -> (style: String?, color: String?) {
        var style: String? = nil; var color: String? = nil
        for part in content.components(separatedBy: ",") {
            let t = part.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix(".") {
                let fontToken = String(t.dropFirst()).trimmingCharacters(in: .whitespaces)
                if Self.isSemanticStyleToken(fontToken) {
                    style = fontToken
                }
            } else if t.lowercased().hasPrefix("color:") {
                let colToken = String(t.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                if Self.isSemanticStyleToken(colToken) {
                    color = colToken
                }
            } else if Self.isSemanticStyleToken(t) {
                color = t
            }
        }
        return (style, color)
    }
}
