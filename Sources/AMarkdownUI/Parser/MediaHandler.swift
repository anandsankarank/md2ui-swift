//
//  MediaHandler.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import Foundation

// MARK: - Media Handler (::: video, ::: audio, ::: embed)
final class MediaHandler: MarkdownLineHandler, MarkdownResettableHandler, MarkdownFinalizableHandler {
    unowned let parser: any MarkdownParserContext

    private var inMediaBlock = false
    private var currentKind: MarkdownMediaKind?
    private var currentURL: String = ""
    private var currentAttributes: [String: String] = [:]
    private var currentTitle: String?

    init(parser: any MarkdownParserContext) {
        self.parser = parser
    }

    func reset() {
        inMediaBlock = false
        currentKind = nil
        currentURL = ""
        currentAttributes = [:]
        currentTitle = nil
    }

    func finalize() {
        if inMediaBlock, let kind = currentKind, !currentURL.isEmpty {
            emitMedia(kind: kind)
        }
        reset()
    }

    func handle(line: String, trimmed: String) -> Bool {
        if inMediaBlock {
            if trimmed == ":::" {
                if let kind = currentKind, !currentURL.isEmpty {
                    emitMedia(kind: kind)
                }
                inMediaBlock = false
                currentKind = nil
                return true
            }

            // Parse attribute line or caption
            if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") || trimmed.hasPrefix("/") {
                currentURL = trimmed
            } else if let colonIdx = trimmed.firstIndex(of: ":") {
                let key = String(trimmed[..<colonIdx]).lowercased().trimmingCharacters(in: .whitespaces)
                let val = String(trimmed[trimmed.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                if key == "title" || key == "caption" {
                    currentTitle = MarkdownMediaParser.cleanQuotes(val)
                } else if key == "url" || key == "src" {
                    currentURL = MarkdownMediaParser.cleanQuotes(val)
                } else if key == "http" || key == "https" {
                    currentURL = trimmed
                } else {
                    currentAttributes[key] = MarkdownMediaParser.cleanQuotes(val)
                }
            } else if !trimmed.isEmpty {
                // Bare flags or title
                if trimmed.lowercased() == "loop" || trimmed.lowercased() == "autoplay" || trimmed.lowercased() == "muted" {
                    currentAttributes[trimmed.lowercased()] = "true"
                } else if currentTitle == nil {
                    currentTitle = trimmed
                }
            }
            return true
        }

        guard trimmed.hasPrefix(":::") else { return false }
        let afterTriple = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        let lower = afterTriple.lowercased()

        let kind: MarkdownMediaKind
        let prefixLength: Int
        if lower.hasPrefix("video") {
            kind = .video
            prefixLength = 5
        } else if lower.hasPrefix("audio") {
            kind = .audio
            prefixLength = 5
        } else if lower.hasPrefix("embed") {
            kind = .embed
            prefixLength = 5
        } else {
            return false
        }

        // Must be followed by space or end of token
        let remainder = String(afterTriple.dropFirst(prefixLength)).trimmingCharacters(in: .whitespaces)

        // Check if single-line container ending with :::
        var content = remainder
        var isSingleLine = false
        if content.hasSuffix(":::") {
            content = String(content.dropLast(3)).trimmingCharacters(in: .whitespaces)
            isSingleLine = true
        }

        // Parse attributes and URL from content
        let attributes = MarkdownMediaParser.parseAttributes(from: content)
        var url = ""

        // Extract first standalone token that looks like a URL or src
        if let explicitSrc = attributes["src"] ?? attributes["url"] {
            url = explicitSrc
        } else {
            // First token before any key:value
            let tokens = content.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
            if let first = tokens.first {
                if first.hasPrefix("http://") || first.hasPrefix("https://") || first.hasPrefix("/") {
                    url = MarkdownMediaParser.cleanQuotes(first)
                } else if !first.contains(":") {
                    url = MarkdownMediaParser.cleanQuotes(first)
                }
            }
        }

        if isSingleLine {
            let media = MarkdownMediaParser.buildMedia(
                kind: kind,
                url: url,
                defaultTitle: attributes["title"] ?? attributes["caption"],
                attributes: attributes
            )
            parser.closeImplicitBlocks()
            parser.emitStart(.media(media))
            parser.emitEnd(.media(media))
            return true
        } else {
            parser.closeImplicitBlocks()
            inMediaBlock = true
            currentKind = kind
            currentURL = url
            currentAttributes = attributes
            currentTitle = attributes["title"] ?? attributes["caption"]
            return true
        }
    }

    private func emitMedia(kind: MarkdownMediaKind) {
        let media = MarkdownMediaParser.buildMedia(
            kind: kind,
            url: currentURL,
            defaultTitle: currentTitle,
            attributes: currentAttributes
        )
        parser.emitStart(.media(media))
        parser.emitEnd(.media(media))
    }

    // Static helper for linter single-line detection
    public static func parseSingleLine(remainder: String) -> Bool {
        let lower = remainder.lowercased().trimmingCharacters(in: .whitespaces)
        if lower.hasPrefix("video") || lower.hasPrefix("audio") || lower.hasPrefix("embed") {
            return lower.hasSuffix(":::")
        }
        return false
    }
}
