//
//  InterpolationInlineHandler.swift
//  MarkdownUI
//

// Handles inline variable interpolation tokens. Supported forms:
//
//   {{key}}                         — substitute value of key
//   {{key|fallback}}                — use fallback when key is absent
//   {{key||format}}                 — apply format, no fallback
//   {{key|fallback|format}}         — fallback + format
//
//   Brace-block style (new, explicit):
//   {{key}{style}}                  — e.g. {{status}{red}}, {{label}{.bold}}
//   {{key|fallback}{red}}           — fallback + brace-block color
//   {{key||currency}{.headline}}    — format + brace-block font
//   {{key|fallback|format}{.bold,blue}} — all segments + brace-block style
//
//   4th-pipe explicit style:
//   {{key|||style}}                 — key with style, empty fallback + format
//   {{key|fallback||style}}         — key, fallback, style (no format)
//   {{key||format|style}}           — key, format, style (no fallback)
//   {{key|fallback|format|style}}   — all four segments
//
//   Escaped pipes in segments (literal '|' in fallback or format):
//   {{msg|contact: Bob\|Alice}}     — fallback = "contact: Bob|Alice"
//
//   Legacy style suffix (backward compat):
//   {{key:.bold,red}}               — last-segment ":." heuristic still fires
//
// Must be registered before CustomStyleInlineHandler because both start with '{';
// this handler requires "{{" and falls through on a single brace.
struct InterpolationInlineHandler: MarkdownInlineHandler {
    func parse(in text: String, at index: String.Index, context: inout InlineParseContext) -> String.Index? {
        guard text[index] == "{" else { return nil }
        let next = text.index(after: index)
        guard next < text.endIndex, text[next] == "{" else { return nil }

        let contentStart = text.index(after: next)
        var cur = contentStart
        while cur < text.endIndex {
            if text[cur] == "}" {
                let afterFirst = text.index(after: cur)
                guard afterFirst < text.endIndex, text[afterFirst] == "}" else {
                    cur = text.index(after: cur)
                    continue
                }
                let content = String(text[contentStart..<cur]).trimmingCharacters(in: .whitespaces)
                guard !content.isEmpty else { return nil }

                var font: MarkdownFontPalette.MarkdownFont? = nil
                var color: MarkdownColorPalette.MarkdownColor? = nil
                let key: String
                let fallback: String?
                let format: String?

                // Step 1: check for trailing brace-block style notation "core}{style}".
                let (core, braceStyle) = extractInterpolationStyleBlock(from: content)
                if let styleStr = braceStyle {
                    (font, color) = parseStyleTag(styleStr)
                    let segs = splitInterpolationPipes(core)
                    (key, fallback, format) = parseInterpolationSegments(Array(segs.prefix(3)))
                } else {
                    let allSegs = splitInterpolationPipes(content)
                    if allSegs.count >= 4 {
                        // 4th pipe segment is explicit style.
                        let styleStr = allSegs[3].trimmingCharacters(in: .whitespaces)
                        if !styleStr.isEmpty { (font, color) = parseStyleTag(styleStr) }
                        (key, fallback, format) = parseInterpolationSegments(Array(allSegs.prefix(3)))
                    } else {
                        // Backward compat: try ":.<font>" heuristic on last segment.
                        var segs = allSegs
                        let lastIdx = min(segs.count - 1, 2)
                        let lastRaw = segs[lastIdx].trimmingCharacters(in: .whitespaces)
                        let (lastContent, legacyStyle) = extractLegacyStyleSuffix(from: lastRaw)
                        if let styleStr = legacyStyle { (font, color) = parseStyleTag(styleStr) }
                        segs[lastIdx] = lastContent
                        (key, fallback, format) = parseInterpolationSegments(Array(segs.prefix(3)))
                    }
                }

                guard !key.isEmpty else { return nil }

                context.flush()
                let tag = MarkdownTag.interpolation(
                    key: key, fallback: fallback, format: format, font: font, color: color)
                context.parser.emitStart(tag)
                context.parser.emitCharacters(key)
                context.parser.emitEnd(tag)
                return text.index(after: afterFirst)
            }
            cur = text.index(after: cur)
        }
        return nil
    }

    // Backward-compat: finds the last ":.<font>" suffix (colon immediately followed by dot).
    // Returns (contentBefore, styleAfterColon) or (original, nil).
    private func extractLegacyStyleSuffix(from segment: String) -> (String, String?) {
        var pos = segment.endIndex
        while pos > segment.startIndex {
            pos = segment.index(before: pos)
            if segment[pos] == ":" {
                let afterColon = segment.index(after: pos)
                if afterColon < segment.endIndex, segment[afterColon] == "." {
                    return (String(segment[..<pos]), String(segment[afterColon...]))
                }
            }
        }
        return (segment, nil)
    }

    // Parses style strings such as ".font,color", "color", ".font".
    // Tokens starting with "." are font names; others are color names.
    private func parseStyleTag(_ style: String) -> (MarkdownFontPalette.MarkdownFont?, MarkdownColorPalette.MarkdownColor?) {
        var font: MarkdownFontPalette.MarkdownFont? = nil
        var color: MarkdownColorPalette.MarkdownColor? = nil
        for part in style.components(separatedBy: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if part.hasPrefix(".") {
                let fontToken = String(part.dropFirst()).trimmingCharacters(in: .whitespaces)
                if CustomStyleInlineHandler.isSemanticStyleToken(fontToken) {
                    font = MarkdownFontPalette.MarkdownFont.font(for: fontToken.lowercased())
                }
            } else if part.lowercased().hasPrefix("color:") {
                let cVal = String(part.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                if CustomStyleInlineHandler.isSemanticStyleToken(cVal) {
                    color = MarkdownColorPalette.MarkdownColor.color(for: cVal)
                }
            } else if CustomStyleInlineHandler.isSemanticStyleToken(part) {
                color = MarkdownColorPalette.MarkdownColor.color(for: part)
            }
        }
        return (font, color)
    }
}
