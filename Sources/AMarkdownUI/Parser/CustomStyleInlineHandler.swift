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
        context.flush()
        if tagContent.isEmpty {
            if let last = context.openCustomStyles.popLast() {
                context.parser.emitEnd(last)
            }
        } else {
            let (styleStr, colorStr) = parseStyleTag(tagContent)
            let font = styleStr.map { MarkdownFontPalette.MarkdownFont.font(for: $0.lowercased()) }
            let color = colorStr.map { MarkdownColorPalette.MarkdownColor.color(for: $0) }
            let tag = MarkdownTag.customStyle(font: font, color: color)
            context.parser.emitStart(tag)
            context.openCustomStyles.append(tag)
        }
        return text.index(after: braceClose)
    }

    private func parseStyleTag(_ content: String) -> (style: String?, color: String?) {
        var style: String? = nil; var color: String? = nil
        for part in content.components(separatedBy: ",") {
            let t = part.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix(".") {
                style = String(t.dropFirst())
            } else if t.lowercased().hasPrefix("color:") {
                color = String(t.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            } else if !t.isEmpty {
                color = t
            }
        }
        return (style, color)
    }
}
