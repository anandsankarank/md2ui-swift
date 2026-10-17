//
//  ImageHandler.swift
//  MarkdownUI
//

// MARK: - Standalone Image Handler (![alt](url){style:circle size:80x100})
struct ImageHandler: MarkdownLineHandler {
    unowned let parser: any MarkdownParserContext
    func handle(line: String, trimmed: String) -> Bool {
        guard trimmed.hasPrefix("![") else { return false }
        let afterBang = trimmed.index(trimmed.startIndex, offsetBy: 2)
        guard let bracketClose = trimmed[afterBang...].firstIndex(of: "]") else { return false }
        let afterBracket = trimmed.index(after: bracketClose)
        guard afterBracket < trimmed.endIndex, trimmed[afterBracket] == "(" else { return false }
        let parenStart = trimmed.index(after: afterBracket)
        guard let parenClose = trimmed[parenStart...].firstIndex(of: ")") else { return false }
        let alt = String(trimmed[afterBang..<bracketClose])
        let url = String(trimmed[parenStart..<parenClose]).trimmingCharacters(in: .whitespaces)
        guard !url.isEmpty else { return false }

        // Skip optional whitespace between ) and { to support both ![](url){...} and ![](url) {...}
        var attrIndex = trimmed.index(after: parenClose)
        while attrIndex < trimmed.endIndex && trimmed[attrIndex] == " " {
            attrIndex = trimmed.index(after: attrIndex)
        }

        // Check for media kinds (video, audio, embed)
        if let mediaKind = MarkdownMediaParser.detectKind(alt: alt, url: url) {
            let attrDict: [String: String]
            if attrIndex != trimmed.endIndex, trimmed[attrIndex] == "{", trimmed.last == "}" {
                let attrStart = trimmed.index(after: attrIndex)
                let attrEnd = trimmed.index(before: trimmed.endIndex)
                attrDict = MarkdownMediaParser.parseAttributes(from: String(trimmed[attrStart..<attrEnd]))
            } else {
                attrDict = [:]
            }
            let defaultTitle = MarkdownMediaParser.extractTitle(from: alt)
            let media = MarkdownMediaParser.buildMedia(
                kind: mediaKind,
                url: url,
                defaultTitle: defaultTitle,
                attributes: attrDict
            )
            parser.closeImplicitBlocks()
            parser.emitStart(.media(media))
            parser.emitEnd(.media(media))
            return true
        }

        let attributes: MarkdownImageAttributes
        if attrIndex == trimmed.endIndex {
            // Plain form: ![alt](url)
            attributes = .default
        } else if trimmed[attrIndex] == "{", trimmed.last == "}" {
            // Attribute form: ![alt](url){key:value key:value} or ![alt](url) {key:value}
            let attrStart = trimmed.index(after: attrIndex)
            let attrEnd = trimmed.index(before: trimmed.endIndex)
            attributes = MarkdownImageAttributes.parse(from: String(trimmed[attrStart..<attrEnd]))
        } else {
            return false
        }
        parser.closeImplicitBlocks()
        parser.emitStart(.image(alt: alt, url: url, attributes: attributes))
        parser.emitEnd(.image(alt: alt, url: url, attributes: attributes))
        return true
    }
}
